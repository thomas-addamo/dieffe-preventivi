import { APP_GUIDE } from "@/lib/help-guide";
import { COMMON_RULES, IPHONE_GUIDE, MAC_GUIDE } from "@/lib/help-guide-native";

export type HelpPlatform = "mac" | "iphone" | "web";

/** Le app native si presentano nello User-Agent; tutto il resto è il sito (o l'app desktop che lo mostra). */
export function helpPlatform(userAgent: string | null): HelpPlatform {
  if (/\bDieffeMac\//.test(userAgent ?? "")) return "mac";
  if (/\bDieffeiOS\//.test(userAgent ?? "")) return "iphone";
  return "web";
}

const PLATFORMS: Record<HelpPlatform, { name: string; guide: string; other: [string, string] }> = {
  mac: { name: "l'app nativa per Mac", guide: MAC_GUIDE, other: ["App per iPhone", IPHONE_GUIDE] },
  iphone: { name: "l'app per iPhone", guide: IPHONE_GUIDE, other: ["App per Mac", MAC_GUIDE] },
  web: { name: "il sito o l'app desktop", guide: APP_GUIDE, other: ["App per iPhone", IPHONE_GUIDE] },
};

/**
 * La guida per chi sta chiedendo: prima quella della sua app, poi l'altra
 * (serve se chiede «e dall'iPhone come si fa?»).
 */
export function guideFor(platform: HelpPlatform): { name: string; text: string } {
  const { name, guide, other } = PLATFORMS[platform];
  return {
    name,
    text: [guide, COMMON_RULES, `--- SOLO SE CHIEDE DI UN'ALTRA APP: ${other[0]} ---\n${other[1]}`].join("\n\n"),
  };
}
