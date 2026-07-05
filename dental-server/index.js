const express = require('express');
const cors = require('cors');
const axios = require('axios');
const rateLimit = require('express-rate-limit');
require('dotenv').config();

const app = express();

// ─── Environment ───
const GEMINI_API_KEY = process.env.GEMINI_API_KEY;
const GEMINI_MODEL = process.env.GEMINI_MODEL || 'gemini-2.0-flash';
const PORT = process.env.PORT || 3000;
const NODE_ENV = process.env.NODE_ENV || 'development';

if (!GEMINI_API_KEY) {
  console.error('❌ GEMINI_API_KEY is missing in .env');
  process.exit(1);
}

// ─── CORS: Safe for Flutter (mobile/desktop/web) ───
// Flutter http client does NOT send cookies by default, so credentials is false
const allowedOrigins = (process.env.ALLOWED_ORIGINS || '').split(',').map(o => o.trim()).filter(Boolean);

app.use(cors({
  origin: (origin, callback) => {
    // Allow requests with no origin (mobile apps, curl, Postman)
    if (!origin) return callback(null, true);
    if (allowedOrigins.length === 0) return callback(null, true); // dev mode
    if (allowedOrigins.includes(origin)) return callback(null, true);
    return callback(new Error(`Origin ${origin} not allowed by CORS`), false);
  },
  methods: ['GET', 'POST', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'Accept'],
  credentials: false // Flutter http package doesn't use cookies by default
}));

app.use(express.json({ limit: '50mb' }));

// ─── Rate Limiting: Protect Gemini Free Tier ───
const geminiLimiter = rateLimit({
  windowMs: 60 * 1000, // 1 minute
  max: 15, // 15 requests per minute per IP (Gemini free tier ~60/min, keep buffer)
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({
      error: 'Rate limit exceeded. Please wait a moment and try again.',
      code: 'RATE_LIMITED'
    });
  }
});

// ─── Helpers ───
function classifyGeminiError(error) {
  const status = error.response?.status;
  const data = error.response?.data;
  const message = data?.error?.message || error.message;

  if (status === 429) {
    return { status: 429, code: 'GEMINI_RATE_LIMIT', message: 'Gemini API rate limit reached. Retry in 60 seconds.' };
  }
  if (status === 400) {
    if (message.includes('API key not valid')) {
      return { status: 401, code: 'INVALID_API_KEY', message: 'Gemini API key is invalid or revoked.' };
    }
    if (message.includes('exceeds')) {
      return { status: 413, code: 'PAYLOAD_TOO_LARGE', message: 'Image or request is too large for Gemini.' };
    }
    return { status: 400, code: 'BAD_REQUEST', message: `Gemini rejected the request: ${message}` };
  }
  if (status === 403) {
    return { status: 403, code: 'FORBIDDEN', message: 'Gemini API access denied. Check API key permissions.' };
  }
  if (status >= 500) {
    return { status: 502, code: 'GEMINI_UNAVAILABLE', message: 'Gemini service is temporarily unavailable. Please retry.' };
  }
  return { status: 500, code: 'INTERNAL_ERROR', message: `Proxy error: ${message}` };
}

async function callGemini(body, retries = 2) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${GEMINI_API_KEY}`;

  // Ensure JSON mode is set if requested by client
  if (!body.generationConfig) body.generationConfig = {};

  let lastError;
  for (let attempt = 0; attempt <= retries; attempt++) {
    try {
      console.log(`📤 Gemini request (attempt ${attempt + 1})...`);
      const response = await axios.post(url, body, {
        headers: { 'Content-Type': 'application/json' },
        timeout: 45000, // 45s for large images
        maxContentLength: 50 * 1024 * 1024,
        maxBodyLength: 50 * 1024 * 1024,
      });
      console.log(`📥 Gemini response: ${response.status}`);
      return response.data;
    } catch (error) {
      lastError = error;
      const classified = classifyGeminiError(error);

      // Retry only on rate limit or server errors
      if ((classified.status === 429 || classified.status >= 500) && attempt < retries) {
        const delay = Math.pow(2, attempt) * 1000; // 1s, 2s
        console.log(`⏳ Retrying in ${delay}ms...`);
        await new Promise(r => setTimeout(r, delay));
        continue;
      }
      throw classified;
    }
  }
  throw classifyGeminiError(lastError);
}

function validateGeminiBody(body) {
  if (!body || typeof body !== 'object') return 'Request body must be a JSON object';
  if (!Array.isArray(body.contents)) return 'Missing "contents" array';
  for (const content of body.contents) {
    if (!Array.isArray(content.parts)) return 'Each content must have "parts" array';
  }
  return null;
}

// ─── Routes ───

app.post('/api/analyze-xray', geminiLimiter, async (req, res) => {
  try {
    const validationError = validateGeminiBody(req.body);
    if (validationError) {
      return res.status(400).json({ error: validationError, code: 'VALIDATION_ERROR' });
    }
    // Force JSON mode for X-ray analysis
    req.body.generationConfig = {
      ...req.body.generationConfig,
      responseMimeType: 'application/json'
    };
    const data = await callGemini(req.body);
    res.json(data);
  } catch (err) {
    console.error('❌ analyze-xray:', err);
    res.status(err.status || 500).json({ error: err.message, code: err.code || 'INTERNAL_ERROR' });
  }
});

app.post('/api/treatment-plan', geminiLimiter, async (req, res) => {
  try {
    const validationError = validateGeminiBody(req.body);
    if (validationError) {
      return res.status(400).json({ error: validationError, code: 'VALIDATION_ERROR' });
    }
    req.body.generationConfig = {
      ...req.body.generationConfig,
      responseMimeType: 'application/json'
    };
    const data = await callGemini(req.body);
    res.json(data);
  } catch (err) {
    console.error('❌ treatment-plan:', err);
    res.status(err.status || 500).json({ error: err.message, code: err.code || 'INTERNAL_ERROR' });
  }
});

app.post('/api/chat', geminiLimiter, async (req, res) => {
  try {
    const validationError = validateGeminiBody(req.body);
    if (validationError) {
      return res.status(400).json({ error: validationError, code: 'VALIDATION_ERROR' });
    }
    // Chat stays text (no JSON mode forced)
    const data = await callGemini(req.body);
    res.json(data);
  } catch (err) {
    console.error('❌ chat:', err);
    res.status(err.status || 500).json({ error: err.message, code: err.code || 'INTERNAL_ERROR' });
  }
});

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    model: GEMINI_MODEL,
    mode: NODE_ENV,
    timestamp: new Date().toISOString()
  });
});

app.use((req, res) => {
  res.status(404).json({ error: 'Not found', code: 'ROUTE_NOT_FOUND' });
});

// ─── Start ───
app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Dental AI Server running`);
  console.log(`🌐 Port: ${PORT}`);
  console.log(`🤖 Model: ${GEMINI_MODEL}`);
  console.log(`🛡️  Rate limit: 15 req/min per IP`);
  console.log(`📡 Routes: POST /api/analyze-xray, /api/treatment-plan, /api/chat`);
  console.log(`💡 Health check: GET /health\n`);
});