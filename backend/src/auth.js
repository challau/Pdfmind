import { Router } from "express";
import { rateLimit } from "express-rate-limit";
import { randomBytes, scrypt, timingSafeEqual, createHash } from "node:crypto";
import { promisify } from "node:util";
import { z } from "zod";
import { failure, users, sessions } from "./db.js";

const derive = promisify(scrypt);
const hash = (token) => createHash("sha256").update(token).digest("hex");
const credentials = z.object({
  email: z
    .email()
    .max(254)
    .transform((s) => s.toLowerCase()),
  password: z.string().min(8).max(128),
});
const profile = ({ _id, name, email }) => ({ _id, name, email });
const cookie = {
  httpOnly: true,
  sameSite: "lax",
  secure: process.env.NODE_ENV === "production",
  path: "/",
};
async function signIn(req, res, user) {
  const token = randomBytes(32).toString("hex");
  const maxAge = 7 * 86400000;
  if (req.cookies.sid) await sessions.deleteOne({ _id: hash(req.cookies.sid) });
  await sessions.insertOne({
    _id: hash(token),
    userId: user._id,
    expiresAt: new Date(Date.now() + maxAge),
  });
  res.cookie("sid", token, { ...cookie, maxAge }).json(profile(user));
}
export async function authenticated(req, res, next) {
  const session =
    req.cookies.sid &&
    (await sessions.findOne({
      _id: hash(req.cookies.sid),
      expiresAt: { $gt: new Date() },
    }));
  if (!session) throw failure(401, "Please log in again.");
  req.owner = session.userId;
  next();
}
export const auth = Router();
const limit = rateLimit({
  windowMs: 15 * 60000,
  limit: 30,
  message: { error: "Too many attempts. Try again in 15 minutes." },
});
auth.post("/signup", limit, async (req, res) => {
  const { email, password, name } = credentials
    .extend({ name: z.string().trim().min(1).max(60) })
    .parse(req.body);
  const salt = randomBytes(16).toString("hex");
  const digest = (await derive(password, salt, 64)).toString("hex");
  let result;
  try {
    result = await users.insertOne({ email, name, salt, digest });
  } catch (e) {
    if (e.code === 11000)
      throw failure(409, "An account with that email already exists.");
    throw e;
  }
  await signIn(req, res, { _id: result.insertedId, email, name });
});
auth.post("/login", limit, async (req, res) => {
  const { email, password } = credentials.parse(req.body);
  const user = await users.findOne({ email });
  const digest = await derive(password, user?.salt || "missing-user", 64);
  if (!user || !timingSafeEqual(digest, Buffer.from(user.digest, "hex")))
    throw failure(401, "Incorrect email or password.");
  await signIn(req, res, user);
});
auth.post("/logout", async (req, res) => {
  if (req.cookies.sid) await sessions.deleteOne({ _id: hash(req.cookies.sid) });
  res.clearCookie("sid", cookie).sendStatus(204);
});
auth.get("/me", authenticated, async (req, res) =>
  res.json(profile(await users.findOne({ _id: req.owner }))),
);
