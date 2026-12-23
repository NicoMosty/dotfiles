import type {
  ExtensionAPI,
  ExtensionContext,
} from "@earendil-works/pi-coding-agent";
import { spawn } from "node:child_process";
import { randomUUID } from "node:crypto";
import { mkdtempSync, writeFileSync, chmodSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

/**
 * sudo-ask v3: autorizacion de sudo con input enmascarado (***).
 *
 * Flujo cuando el LLM usa sudo en `bash`:
 *  1. Via rapida: si `sudo -n true` pasa, el comando sigue tal cual.
 *  2. Si no: confirmacion + cuadro de contraseña con ***.
 *  3. Se verifica con `sudo -S -v` y el comando se reescribe para usar
 *     `sudo -A` con un helper askpass temporal (permiso 600, se borra
 *     al terminar). La contraseña nunca aparece en el transcript.
 *
 * Auto-aprendizaje: si un comando sudo falla pidiendo contraseña aun
 * cuando el check decia "vigente", se marca el check como no fiable y
 * desde entonces siempre se pide contraseña (ver /sudo-diag).
 *
 * Comandos: /sudo-auth, /sudo-drop, /sudo-diag.
 */

function hasSudoInvocation(cmd: string): boolean {
  return /(^|[\s;&|(`])sudo(\s|$)/.test(cmd);
}

function looksLikeSudoPasswordFailure(output: string): boolean {
  return /a password is required|a terminal is required|no tty present|no askpass program specified/i.test(
    output,
  );
}

function sudoTimestampValid(): Promise<boolean> {
  return new Promise((resolve) => {
    const c = spawn("sudo", ["-n", "true"], { stdio: "ignore" });
    c.on("error", () => resolve(false));
    c.on("close", (code) => resolve(code === 0));
  });
}

/** Verifica la contraseña (y de paso intenta activar el timestamp). */
function sudoProbe(password: string): Promise<{ ok: boolean; output: string }> {
  return new Promise((resolve) => {
    const child = spawn("sudo", ["-S", "-p", "", "-v"], {
      stdio: ["pipe", "pipe", "pipe"],
    });
    let out = "";
    child.stdout.on("data", (d) => (out += d.toString()));
    child.stderr.on("data", (d) => (out += d.toString()));
    child.on("error", (err) => resolve({ ok: false, output: err.message }));
    child.on("close", (code) => resolve({ ok: code === 0, output: out }));
    child.stdin.write(password + "\n");
    child.stdin.end();
  });
}

/** Crea un helper askpass temporal con la contraseña (modo 700: solo
 * el dueño puede leerlo y sudo necesita ejecutarlo). */
function createAskpassHelper(password: string): string {
  const dir = mkdtempSync(join(tmpdir(), "pi-sudo-"));
  const file = join(dir, "askpass.sh");
  const escaped = password.replace(/'/g, `'\\''`);
  writeFileSync(file, `#!/bin/sh\nprintf '%s\\n' '${escaped}'\n`, {
    mode: 0o700,
  });
  chmodSync(file, 0o700);
  return file;
}

function removeAskpassHelper(file: string): void {
  try {
    rmSync(join(file, ".."), { recursive: true, force: true });
  } catch {
    // mejor esfuerzo: si no se puede borrar, expira con /tmp
  }
}

/** Reescribe el comando para usar `sudo -A` con el helper dado. */
function rewriteWithAskpass(cmd: string, helper: string): string {
  const withFlag = cmd.replace(/(^|[\s;&|(`])sudo(?=\s|$)/g, "$1sudo -A");
  return `SUDO_ASKPASS=${helper} ${withFlag}`;
}

/** Cuadro de contraseña con eco enmascarado (***). */
class PasswordPrompt {
  private value = "";
  private command = "";
  onDone?: (password: string | null) => void;
  private requestRender?: () => void;

  constructor(command?: string) {
    this.command = command ?? "";
  }

  bindRender(fn: () => void) {
    this.requestRender = fn;
  }

  private redraw() {
    this.requestRender?.();
  }

  handleInput(data: string): void {
    if (data === "\r" || data === "\n") {
      this.onDone?.(this.value);
      return;
    }
    if (data === "\x1b" || data === "\x03") {
      // escape o ctrl+c -> cancelar
      this.onDone?.(null);
      return;
    }
    if (data === "\x7f" || data === "\b" || data === "\x1b[3~") {
      // backspace / delete
      this.value = this.value.slice(0, -1);
      this.redraw();
      return;
    }
    // Pegado: varios caracteres de una vez (sin secuencias de escape).
    if (data.length > 1 && !data.includes("\x1b")) {
      for (const ch of data) {
        if (ch === "\r" || ch === "\n") continue;
        const code = ch.charCodeAt(0);
        if (code >= 32 && code !== 127) this.value += ch;
      }
      this.redraw();
      return;
    }
    // Solo caracteres imprimibles sueltos (evita secuencias de control)
    if (data.length === 1) {
      const code = data.charCodeAt(0);
      if (code >= 32 && code !== 127) {
        this.value += data;
        this.redraw();
      }
    }
  }

  render(width: number): string[] {
    const boxW = Math.max(32, Math.min(58, width));
    const inner = boxW - 4;
    const fit = (s: string) =>
      s.length > inner ? s.slice(0, inner - 1) + "…" : s;
    const row = (s: string) => `│ ${fit(s).padEnd(inner)} │`;
    const edge = (l: string, r: string) => l + "─".repeat(boxW - 2) + r;
    const shown = Math.min(this.value.length, Math.max(0, inner - 16));
    return [
      edge("╭", "╮"),
      row("◆  sudo requerido"),
      row(""),
      row(this.command ? `$ ${this.command}` : "Autorización de sudo"),
      row(""),
      row(`Contraseña  ${"*".repeat(shown)}▊`),
      row(""),
      row("Enter = aceptar    Esc = cancelar"),
      edge("╰", "╯"),
    ];
  }

  invalidate(): void {}
}

async function askPassword(
  ctx: ExtensionContext,
  command?: string,
): Promise<string | null> {
  return ctx.ui.custom<string | null>(
    (tui, _theme, _kb, done) => {
      const prompt = new PasswordPrompt(command);
      prompt.bindRender(() => tui.requestRender());
      prompt.onDone = (pw) => done(pw);
      return prompt;
    },
    { overlay: true, overlayOptions: { width: 60, anchor: "center" } },
  );
}

/** Ejecuta un comando shell y captura salida combinada + exit code. */
function runShell(
  cmd: string,
  cwd: string,
  extraEnv?: Record<string, string>,
): Promise<{ output: string; exitCode: number }> {
  return new Promise((resolve) => {
    const child = spawn("sh", ["-c", cmd], {
      cwd,
      env: { ...process.env, ...extraEnv },
      stdio: ["ignore", "pipe", "pipe"],
    });
    let out = "";
    child.stdout.on("data", (d) => (out += d.toString()));
    child.stderr.on("data", (d) => (out += d.toString()));
    child.on("error", (err) =>
      resolve({ output: `No se pudo ejecutar: ${err.message}`, exitCode: 1 }),
    );
    child.on("close", (code) => resolve({ output: out, exitCode: code ?? 1 }));
  });
}

export default function (pi: ExtensionAPI) {
  // Si el check `sudo -n` miente (dice vigente pero sudo igual pide
  // contraseña), se aprende en tool_result y se deja de confiar en el.
  let timestampCheckUnreliable = false;
  // Helpers askpass pendientes, por toolCallId, para borrarlos al terminar.
  const pendingHelpers = new Map<string, string>();
  // Contraseña en caché SOLO en memoria (nunca en transcript ni persistente
  // en disco), para no pedirla en cada comando sudo de la sesión.
  let cachedPassword: string | null = null;

  pi.on("tool_call", async (event, ctx) => {
    if (event.toolName !== "bash") return;
    const input = event.input as { command?: string };
    const cmd = input.command ?? "";
    if (!hasSudoInvocation(cmd)) return;

    // Reutilizar la contraseña ya autorizada en esta sesión (cache en memoria).
    let password: string | null = cachedPassword;
    if (!password) {
      // Via rapida: timestamp vigente (salvo que ya sepamos que miente).
      if (!timestampCheckUnreliable && (await sudoTimestampValid())) return;

      if (!ctx.hasUI) {
        return {
          block: true,
          reason:
            "El comando usa sudo y pide contraseña, pero esta sesión no tiene UI. " +
            "Corre `sudo -v` en una terminal real primero.",
        };
      }

      const ok = await ctx.ui.confirm(
        "El LLM necesita sudo",
        `Comando:\n\n${cmd}\n\n¿Autorizar sudo para la terminal del LLM?`,
      );
      if (!ok)
        return {
          block: true,
          reason: "El usuario no autorizó el uso de sudo.",
        };

      password = await askPassword(ctx, cmd);
      if (!password)
        return {
          block: true,
          reason: "Autorización de sudo cancelada (sin contraseña).",
        };

      const probe = await sudoProbe(password);
      if (!probe.ok) {
        ctx.ui.notify(
          `sudo rechazó la contraseña o no está permitido.\n${probe.output}`.slice(
            0,
            500,
          ),
          "error",
        );
        return { block: true, reason: "sudo rechazó la contraseña." };
      }
      // Guardar SOLO en memoria para reutilizarla en comandos posteriores.
      cachedPassword = password;
    }

    // Reescribir para `sudo -A`: funciona aunque el timestamp no se
    // comparta con el contexto del comando. La contraseña solo vive en
    // el helper temporal (600), nunca en el transcript.
    const helper = createAskpassHelper(password);
    pendingHelpers.set(event.toolCallId, helper);
    input.command = rewriteWithAskpass(cmd, helper);
    ctx.ui.notify("sudo autorizado para este comando.", "info");
    // No se bloquea: el comando reescrito corre tal cual.
  });

  pi.on("tool_result", async (event, ctx) => {
    const helper = pendingHelpers.get(event.toolCallId);
    if (helper) {
      pendingHelpers.delete(event.toolCallId);
      removeAskpassHelper(helper);
    }
    if (event.toolName !== "bash") return;
    const cmd = (event.input as { command?: string }).command ?? "";
    if (!hasSudoInvocation(cmd)) return;
    const text = event.content
      .map((c) => (c.type === "text" ? c.text : ""))
      .join("\n");
    if (!event.isError && !looksLikeSudoPasswordFailure(text)) return;
    if (!looksLikeSudoPasswordFailure(text)) return;
    if (!timestampCheckUnreliable) {
      timestampCheckUnreliable = true;
      ctx.ui.notify(
        "El check de timestamp de sudo no es fiable en este entorno: " +
          "desde ahora siempre pediré la contraseña con ***.",
        "warning",
      );
    }
    return {
      content: [
        ...event.content,
        {
          type: "text" as const,
          text:
            "Nota de sudo-ask: sudo pidió contraseña y no pudo leerla. " +
            "Vuelve a intentar el comando: esta vez se pedirá la contraseña con ***.",
        },
      ],
    };
  });

  pi.on("session_shutdown", async () => {
    cachedPassword = null;
    for (const helper of pendingHelpers.values()) removeAskpassHelper(helper);
    pendingHelpers.clear();
    for (const helper of bgHelpers.values()) removeAskpassHelper(helper);
    bgHelpers.clear();
  });

  // Comandos `!sudo ...` del usuario (user_bash): bypasan la herramienta
  // `bash`, asi que se interceptan aqui. Se intenta tal cual primero
  // (via rapida si el timestamp sirve) y si sudo pide contraseña se hace
  // el flujo confirm + *** y se reintenta con askpass, todo inline.
  pi.on("user_bash", async (event, ctx) => {
    const cmd = event.command ?? "";
    if (!hasSudoInvocation(cmd)) return;

    const raw = await runShell(cmd, event.cwd);
    if (!looksLikeSudoPasswordFailure(raw.output)) {
      return {
        result: {
          output: raw.output,
          exitCode: raw.exitCode,
          cancelled: false,
          truncated: false,
        },
      };
    }
    // Si el timestamp miente en este entorno, ni siquiera el intento
    // directo vale la pena: ir directo al flujo con contraseña.
    if (!ctx.hasUI) return;

    const ok = await ctx.ui.confirm(
      "sudo necesita contraseña",
      `Comando:\n\n${cmd}\n\n¿Autorizar con tu contraseña?`,
    );
    if (!ok) return;
    const password = await askPassword(ctx, cmd);
    if (!password) return;
    const probe = await sudoProbe(password);
    if (!probe.ok) {
      ctx.ui.notify(
        `sudo rechazó la contraseña o no está permitido.\n${probe.output}`.slice(
          0,
          500,
        ),
        "error",
      );
      return;
    }
    const helper = createAskpassHelper(password);
    try {
      const res = await runShell(rewriteWithAskpass(cmd, helper), event.cwd, {
        SUDO_ASKPASS: helper,
      });
      return {
        result: {
          output: res.output,
          exitCode: res.exitCode,
          cancelled: false,
          truncated: false,
        },
      };
    } finally {
      removeAskpassHelper(helper);
    }
  });

  pi.registerCommand("sudo-auth", {
    description: "Autorizar sudo (pide contraseña con ***)",
    handler: async (_args, ctx) => {
      if (!timestampCheckUnreliable && (await sudoTimestampValid())) {
        ctx.ui.notify("sudo ya está autorizado (timestamp vigente).", "info");
        return;
      }
      const password = await askPassword(ctx, "Autorización manual de sudo");
      if (!password) return;
      const probe = await sudoProbe(password);
      ctx.ui.notify(
        probe.ok
          ? "sudo autorizado."
          : `sudo rechazado.\n${probe.output}`.slice(0, 500),
        probe.ok ? "info" : "error",
      );
    },
  });

  pi.registerCommand("sudo-drop", {
    description: "Revocar el timestamp de sudo (sudo -k)",
    handler: async (_args, ctx) => {
      await new Promise<void>((resolve) => {
        const c = spawn("sudo", ["-k"], { stdio: "ignore" });
        c.on("error", () => resolve());
        c.on("close", () => resolve());
      });
      cachedPassword = null;
      ctx.ui.notify(
        "Timestamp de sudo revocado y contraseña en caché limpia.",
        "info",
      );
    },
  });

  pi.registerCommand("sudo-diag", {
    description: "Diagnóstico de sudo en el entorno de pi",
    handler: async (_args, ctx) => {
      const run = (args: string[]) =>
        new Promise<{ out: string; code: number | null }>((resolve) => {
          const c = spawn(args[0] as string, args.slice(1), {
            stdio: ["ignore", "pipe", "pipe"],
          });
          let out = "";
          c.stdout.on("data", (d) => (out += d.toString()));
          c.stderr.on("data", (d) => (out += d.toString()));
          c.on("error", (e) => resolve({ out: e.message, code: null }));
          c.on("close", (code) => resolve({ out: out.trim(), code }));
        });
      const nCheck = await run(["sudo", "-n", "true"]);
      const ver = await run(["sudo", "-V"]);
      const tty = await run(["tty"]);
      const id = await run(["id", "-u", "-n"]);
      const lines = [
        `sudo -n true -> exit ${nCheck.code} (el gate ${timestampCheckUnreliable ? "YA NO" : "sí"} confía en este check)`,
        `tty -> ${tty.out || "(sin tty)"}`,
        `usuario -> ${id.out}`,
        `sudo -> ${(ver.out.split("\n")[0] ?? "").trim()}`,
        "Pega esto si sudo sigue fallando.",
      ];
      ctx.ui.notify(lines.join("\n"), "info");
    },
  });

  // ---- tareas background con sudo (via bus de pi-background-tasks) ----
  // Las tareas /bg no pasan por la herramienta `bash`, asi que el gate no
  // las ve. Este comando hace el flujo confirm + *** y lanza la tarea con
  // el comando ya reescrito a `sudo -A`. Canales copiados de
  // pi-background-tasks/src/core/extension-api.ts (no importable desde
  // ~/.pi/agent/extensions).
  const BG_REQUEST = "pi-background-tasks:request:v1";
  const BG_RESPONSE = "pi-background-tasks:response:v1";
  const BG_TERMINAL = "pi-background-tasks:terminal:v1";
  const BG_REQ_SCHEMA = "pi-background-tasks.extension-request.v1";

  // Helpers askpass de tareas bg: viven hasta que la tarea termina.
  const bgHelpers = new Map<string, string>();
  let bgTerminalSubscribed = false;

  function ensureBgTerminalSubscription() {
    if (bgTerminalSubscribed) return;
    bgTerminalSubscribed = true;
    pi.events.on(BG_TERMINAL, (data) => {
      try {
        const task = (data as { task?: { id?: string; status?: string } })
          ?.task;
        if (!task?.id || task.status === "running") return;
        const helper = bgHelpers.get(task.id);
        if (helper) {
          bgHelpers.delete(task.id);
          removeAskpassHelper(helper);
        }
      } catch {
        // mejor esfuerzo
      }
    });
  }

  function bgRequest<T>(operation: string, payload: unknown): Promise<T> {
    const requestId = randomUUID();
    return new Promise<T>((resolve, reject) => {
      const timer = setTimeout(() => {
        unsub();
        reject(new Error("sin respuesta del gestor de tareas background"));
      }, 15000);
      const unsub = pi.events.on(BG_RESPONSE, (data) => {
        const res = data as {
          request_id?: string;
          ok?: boolean;
          result?: T;
          error?: string;
        };
        if (res?.request_id !== requestId) return;
        clearTimeout(timer);
        unsub();
        if (res.ok) resolve(res.result as T);
        else reject(new Error(res.error ?? "error desconocido"));
      });
      pi.events.emit(BG_REQUEST, {
        schema_version: BG_REQ_SCHEMA,
        request_id: requestId,
        operation,
        payload,
      });
    });
  }

  pi.registerCommand("bg-sudo", {
    description:
      'Correr comando con sudo en background: /bg-sudo [--name "Nombre"] <comando>',
    handler: async (args, ctx) => {
      const m = (args ?? "").match(/^(?:--name\s+"([^"]+)"\s+)?([\s\S]*)$/);
      const name = (m?.[1] ?? "sudo-bg").trim() || "sudo-bg";
      const cmd = (m?.[2] ?? "").trim();
      if (!cmd) {
        ctx.ui.notify(
          'Uso: /bg-sudo [--name "Nombre"] <comando con sudo>',
          "warning",
        );
        return;
      }
      if (!hasSudoInvocation(cmd)) {
        ctx.ui.notify(
          "El comando no usa sudo: mejor usa /bg directamente.",
          "warning",
        );
        return;
      }
      const ok = await ctx.ui.confirm(
        "sudo en background",
        `Comando:\n\n${cmd}\n\n¿Autorizar y lanzarlo como tarea background?`,
      );
      if (!ok) return;
      const password = await askPassword(ctx, cmd);
      if (!password) return;
      const probe = await sudoProbe(password);
      if (!probe.ok) {
        ctx.ui.notify(
          `sudo rechazó la contraseña.\n${probe.output}`.slice(0, 500),
          "error",
        );
        return;
      }
      const helper = createAskpassHelper(password);
      ensureBgTerminalSubscription();
      try {
        const result = await bgRequest<{
          task?: { id?: string };
          message?: string;
        }>("run", {
          name,
          command: rewriteWithAskpass(cmd, helper),
          isAgent: false,
          notifyOnCompletion: true,
          triggerOnCompletion: false,
        });
        const taskId = result?.task?.id;
        if (taskId) bgHelpers.set(taskId, helper);
        else removeAskpassHelper(helper);
        ctx.ui.notify(
          taskId
            ? `Tarea background con sudo lanzada (${taskId}). Mírala con /tasks.`
            : "Tarea lanzada pero sin id: se borró el helper temporal.",
          taskId ? "info" : "warning",
        );
      } catch (err) {
        removeAskpassHelper(helper);
        ctx.ui.notify(
          `No se pudo lanzar la tarea: ${err instanceof Error ? err.message : String(err)}\n¿Está activo pi-background-tasks?`,
          "error",
        );
      }
    },
  });
}
