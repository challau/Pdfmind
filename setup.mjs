import { randomBytes } from "node:crypto";
import { readFileSync, existsSync, writeFileSync } from "node:fs";
const paths = ["ai/.env", "backend/.env"];
const existing = paths.find(existsSync);
const secret = existing
  ? readFileSync(existing, "utf8").match(/^AI_SECRET=(.+)$/m)?.[1]
  : randomBytes(32).toString("hex");
if (!secret) throw Error("Set AI_SECRET in " + existing);
for (const path of paths)
  if (!existsSync(path)) {
    writeFileSync(
      path,
      readFileSync(path + ".example", "utf8").replace(
        "AI_SECRET=",
        "AI_SECRET=" + secret,
      ),
      { flag: "wx", mode: 0o600 },
    );
  }
