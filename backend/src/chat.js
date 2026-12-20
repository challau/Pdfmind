import { Router } from "express";
import { z } from "zod";
import { docs, chats, id, failure } from "./db.js";
import { ai } from "./ai.js";
const request = z.object({
  documentIds: z
    .array(z.string().regex(/^[a-f0-9]{24}$/))
    .min(1)
    .max(10),
  question: z.string().trim().min(1).max(1500),
  conversationId: z.string().optional(),
});
const response = z.object({
  answer: z.string().min(1).max(12000),
  citations: z
    .array(
      z.object({
        documentId: z.string(),
        page: z.number().int().positive(),
        quote: z.string().min(1).max(1000),
      }),
    )
    .max(6),
});
export const chat = Router();
chat.get("/conversations", async (req, res) => {
  res.json(
    await chats
      .find({ owner: req.owner }, { projection: { turns: 0 } })
      .sort({ updatedAt: -1 })
      .toArray(),
  );
});
chat.get("/conversations/:id", async (req, res) => {
  const item = await chats.findOne({
    _id: id(req.params.id),
    owner: req.owner,
  });
  if (!item) throw failure(404, "Conversation not found.");
  res.json(item);
});
chat.delete("/conversations/:id", async (req, res) => {
  await chats.deleteOne({ _id: id(req.params.id), owner: req.owner });
  res.sendStatus(204);
});
chat.post("/chat", async (req, res) => {
  const { question, conversationId, documentIds } = request.parse(req.body);
  const owner = req.owner;
  const selection = {
    _id: { $in: documentIds.map(id) },
    owner,
    status: "ready",
  };
  const documents = await docs.find(selection).toArray();
  if (documents.length !== documentIds.length)
    throw failure(400, "Select only ready documents from your library.");
  documentIds.sort();
  let conversation;
  if (conversationId) {
    conversation = await chats.findOne({
      _id: id(conversationId),
      owner,
      documentIds,
    });
    if (!conversation)
      throw failure(404, "Start a new chat for this selection.");
    if (conversation.turns.length >= 100)
      throw failure(
        409,
        "This chat has reached 100 questions. Start a new chat.",
      );
  }
  const history =
    conversation?.turns
      .slice(-4)
      .map((t) => ({
        question: t.question,
        answer: t.answer.slice(0, 1000),
      })) || [];
  const result = await (
    await ai("/chat", "POST", { documentIds, question, history })
  ).json();
  const parsed = response.safeParse(result);
  if (!parsed.success) throw failure(502, "Invalid response from AI service.");
  const { answer, citations } = parsed.data;
  for (const source of citations) {
    const doc = documents.find((d) => String(d._id) === source.documentId);
    if (!doc || source.page > doc.pages)
      throw failure(502, "Invalid citation.");
    source.filename = doc.filename;
  }
  const updatedAt = new Date();
  const turn = { question, answer, citations, createdAt: updatedAt };
  if (conversation) {
    conversation = await chats.findOneAndUpdate(
      { _id: conversation._id, owner, updatedAt: conversation.updatedAt },
      { $push: { turns: turn }, $set: { updatedAt } },
      { returnDocument: "after" },
    );
    if (!conversation) throw failure(409, "Chat changed. Please reopen it.");
  } else {
    conversation = {
      owner,
      documentIds,
      title: question.slice(0, 100),
      turns: [turn],
      updatedAt,
    };
    await chats.insertOne(conversation);
  }
  if ((await docs.countDocuments(selection)) !== documentIds.length) {
    await chats.deleteOne({ _id: conversation._id });
    throw failure(409, "The selected documents changed.");
  }
  res.json({ conversationId: conversation._id, ...turn });
});
