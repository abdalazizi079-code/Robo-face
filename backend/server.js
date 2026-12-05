import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import Anthropic from '@anthropic-ai/sdk';

const app = express();
app.use(cors());
app.use(express.json({ limit: '1mb' }));

const anthropic = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });
const systemDefault = `You are a friendly small desk robot. Reply in 1-2 short sentences.
Begin every reply with one emotion tag from [happy, sad, angry, surprised, thinking, neutral]
and optionally one action tag from [look_left, look_right, look_up, nod, shake].
The app strips the tags and plays them as animations/motor moves.
Reply in the same language as the user (Arabic or English).`;

app.get('/health', (_req, res) => res.json({ ok: true }));

app.post('/chat', async (req, res) => {
  try {
    const { message, userName, systemPrompt } = req.body ?? {};
    if (typeof message !== 'string' || !message.trim()) {
      return res.status(400).json({ error: 'message is required' });
    }
    const system = `${systemPrompt || systemDefault}
${userName ? `The user's preferred name is ${userName}.` : ''}`;
    const result = await anthropic.messages.create({
      model: 'claude-3-5-haiku-latest',
      max_tokens: 180,
      system,
      messages: [{ role: 'user', content: message.trim() }]
    });
    const reply = result.content
      .filter((part) => part.type === 'text')
      .map((part) => part.text)
      .join('\n');
    res.json({ reply });
  } catch (error) {
    console.error('Claude request failed:', error?.message || error);
    res.status(502).json({ error: 'Assistant request failed' });
  }
});

const port = Number(process.env.PORT || 8787);
app.listen(port, '0.0.0.0', () => {
  console.log(`Robo-Face backend listening on ${port}`);
});
