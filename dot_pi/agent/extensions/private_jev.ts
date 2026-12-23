import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

export default function (pi: ExtensionAPI) {
  pi.registerTool({
    name: "jev_evaluate",
    label: "Jev Evaluate",
    description:
      "Evaluate a state string against typed TypeSafe Jev questions (noul/choice/score). Use for programmable judgments: urgency, routing, classification, scoring.",
    parameters: Type.Object({
      state: Type.String({ description: "The text/state to evaluate" }),
      questions: Type.Record(Type.String(), Type.Any(), {
        description:
          'Map of questions, e.g. {"urgency":{"type":"noul","instructions":"Does this express urgency?"}}',
      }),
      model: Type.Optional(
        Type.String({ description: "Model, default jev-latest" }),
      ),
    }),
    async execute(_toolCallId, params, signal) {
      let key: string | undefined =
        process.env.TYPESAFE_API_KEY ?? process.env.JEV_API_KEY;
      if (!key) {
        try {
          const { readFileSync } = await import("node:fs");
          const { homedir } = await import("node:os");
          const { join } = await import("node:path");
          key = readFileSync(join(homedir(), "jev_API"), "utf8").trim();
        } catch {}
      }
      if (!key)
        return {
          content: [
            {
              type: "text" as const,
              text: "Missing API key: export TYPESAFE_API_KEY (or JEV_API_KEY).",
            },
          ],
          details: {},
          isError: true,
        };
      const res = await fetch("https://api.typesafe.ai/v1/systemone", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${key}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          state: (params as any).state,
          model: (params as any).model ?? "jev-latest",
          questions: (params as any).questions,
        }),
        signal: signal ?? undefined,
      });
      const text = await res.text();
      if (!res.ok)
        return {
          content: [
            {
              type: "text" as const,
              text: `TypeSafe error ${res.status}: ${text.slice(0, 2000)}`,
            },
          ],
          details: {},
          isError: true,
        };
      return { content: [{ type: "text" as const, text }], details: {} };
    },
  });
}
