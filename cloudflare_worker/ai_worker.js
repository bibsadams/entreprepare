export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    // Preview endpoint for web (CORS enabled)
    if (url.pathname === '/preview') {
      if (request.method === 'OPTIONS') return cors(new Response('', { status: 204 }));
      if (request.method !== 'GET') return cors(json({ error: 'GET only' }, 405));
      const target = url.searchParams.get('target') || '';
      try {
        let u;
        try { u = new URL(target); } catch { return cors(json({ preview: null })); }
        const headers = {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123 Safari/537.36',
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8'
        };
        let resp = await fetch(u.toString(), { headers });
        if (!resp.ok) return cors(json({ preview: null }));
        const html = await resp.text();
        const sample = makeSample(html);
        const preview = extractPreview(sample);
        return cors(json({ preview }));
      } catch (e) {
        return cors(json({ preview: null }));
      }
    }

    if (request.method !== 'POST') {
      return new Response('POST only', { status: 405 });
    }
    let body;
    try { body = await request.json(); } catch { return new Response(JSON.stringify({ error: 'invalid_json'}), { status: 400 }); }

    const type = body.type || 'ideas';
    try {
      switch (type) {
        case 'ideas':
          return await handleIdeas(env, body);
        case 'solutions':
          return await handleSolutions(env, body);
        case 'milestone':
          return await handleMilestone(env, body);
        default:
          return json({ error: 'unknown_type'} , 400);
      }
    } catch (e) {
      return json({ error: 'ai_error', detail: e.message }, 500);
    }
  }
};

function json(obj, status=200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }
  });
}

function cors(response) {
  const h = new Headers(response.headers);
  h.set('Access-Control-Allow-Origin', '*');
  h.set('Access-Control-Allow-Methods', 'GET, OPTIONS, POST');
  h.set('Access-Control-Allow-Headers', 'Content-Type');
  return new Response(response.body, { status: response.status, headers: h });
}

function makeSample(html) {
  const lower = html.toLowerCase();
  const headEnd = lower.indexOf('</head>');
  const bodyExtra = 50000;
  const capNoHead = 150000;
  if (headEnd >= 0) {
    const end = Math.min(html.length, headEnd + 7 + bodyExtra);
    return html.substring(0, end);
  }
  return html.substring(0, Math.min(html.length, capNoHead));
}

function extractPreview(sample) {
  const meta = extractMeta(sample, 'property', 'og:description')
    || extractMeta(sample, 'name', 'twitter:description')
    || extractMeta(sample, 'property', 'twitter:description')
    || extractMeta(sample, 'name', 'description');
  let text = meta;
  if (!text) {
    const m = sample.match(/<script[^>]*type\s*=\s*"application\/ld\+json"[^>]*>([\s\S]*?)<\/script>/i);
    if (m && m[1]) {
      const d = m[1].match(/"description"\s*:\s*"([\s\S]*?)"/);
      if (d) text = d[1];
    }
  }
  if (!text) {
    const paras = [...sample.matchAll(/<p[^>]*>([\s\S]*?)<\/p>/ig)].map(x=>x[1]);
    const clean = (s)=> normalizeSpaces(decode(stripHtml(s))).trim();
    const isEnum = (s)=> /^(step|part)\s*\d+[:).\-]\s*/i.test(s.trimLeft()) || /^\d+\s*[).\-:]\s*/.test(s.trimLeft());
    for (const p of paras) {
      const plain = clean(p);
      if (!plain || plain.length < 40) continue;
      if (isEnum(plain)) continue;
      if (/^(by |posted )/i.test(plain)) continue;
      if (/cookie|subscribe/i.test(plain)) continue;
      text = plain; break;
    }
    if (!text) {
      for (const p of paras) { const plain = clean(p); if (plain) { text = plain; break; } }
    }
  }
  if (!text) return null;
  text = normalizeSpaces(decode(stripHtml(text))).trim();
  if (!text) return null;
  const m = text.match(/[.!?]\s/);
  if (m && m.index >= 60) text = text.substring(0, m.index + 1);
  else if (text.length > 220) text = text.substring(0, 220).trim() + '…';
  text = text.replace(/^\s*\d+\s*[).\-:]\s*/, '');
  text = text.replace(/^(step|part)\s*\d+[:).\-]\s*/i, '');
  return text;
}

function extractMeta(html, attr, value) {
  const re1 = new RegExp('<meta[^>]*' + attr + '=["\']' + value + '["\'][^>]*content=["\'](.*?)["\']', 'is');
  const re2 = new RegExp('<meta[^>]*content=["\'](.*?)["\'][^>]*' + attr + '=["\']' + value + '["\']', 'is');
  const m = html.match(re1) || html.match(re2);
  return m ? m[1] : null;
}

function stripHtml(s){ return s.replace(/<[^>]+>/g,' '); }
function normalizeSpaces(s){ return s.replace(/\s+/g,' '); }
function decode(s){ return s.replace(/&nbsp;/g,' ').replace(/&amp;/g,'&').replace(/&quot;/g,'"').replace(/&#39;/g,"'").replace(/&lt;/g,'<').replace(/&gt;/g,'>'); }

async function runModel(env, prompt) {
  // Workers AI binding: env.AI (enable in dashboard)
  const model = '@cf/meta/llama-3-8b-instruct';
  const messages = [
    { role: 'system', content: 'You output ONLY valid JSON. No prose, no markdown.' },
    { role: 'user', content: prompt }
  ];
  const response = await env.AI.run(model, { messages });
  let raw = (response.response || '').trim();
  // Attempt to extract JSON if model adds text
  const firstBrace = raw.indexOf('{');
  if (firstBrace > 0) raw = raw.slice(firstBrace);
  // Basic sanitation
  try { return JSON.parse(raw); } catch { return { _raw: raw }; }
}

async function handleIdeas(env, body) {
  const query = (body.query || '').toString().trim();
  const limit = Math.min(parseInt(body.limit || 8, 10), 12);
  if (!query) return json({ error: 'missing_query' }, 400);
  const prompt = `Generate up to ${limit} concise actionable startup or small business ideas about: "${query}". Return JSON {"ideas":["idea1","idea2"]} with 5-12 word ideas.`;
  const data = await runModel(env, prompt);
  let ideas = Array.isArray(data.ideas) ? data.ideas.map(String) : [];
  if (!ideas.length && data._raw) {
    ideas = data._raw.split(/\n|;|\. /).map(s=>s.replace(/^[-*\d\.\s]+/,'').trim()).filter(Boolean).slice(0, limit);
  }
  return json({ ideas: ideas.slice(0, limit) });
}

async function handleSolutions(env, body) {
  const activity = (body.activity||'').toString().trim();
  const problem = (body.problem||'').toString().trim();
  const goal = (body.goal||'').toString().trim();
  const limit = Math.min(parseInt(body.limit || 3,10),5);
  if (!activity || !problem) return json({ error: 'missing_fields' }, 400);
  const prompt = `Activity: ${activity}\nProblem: ${problem}\nGoal: ${goal}\nGenerate ${limit} strategic solution objects JSON {"solutions":[{"title":"","rationale":"","steps":["","""]}]} each title <=6 words, 1-sentence rationale, 4-6 concrete steps.`;
  const data = await runModel(env, prompt);
  let solutions = Array.isArray(data.solutions) ? data.solutions : [];
  if (!solutions.length && data._raw) {
    solutions = fallbackParseSolutions(data._raw).slice(0, limit);
  }
  // Normalize
  solutions = solutions.map(s => ({
    title: String(s.title||'').trim(),
    rationale: String(s.rationale||'').trim(),
    steps: Array.isArray(s.steps)? s.steps.map(x=>String(x).trim()).filter(Boolean).slice(0,8):[]
  })).filter(s=>s.title && s.steps.length);
  return json({ solutions: solutions.slice(0, limit) });
}

function fallbackParseSolutions(raw) {
  const blocks = raw.split(/\n\n+/).slice(0,5);
  return blocks.map(b=>{
    const lines = b.split(/\n/).filter(Boolean);
    const title = lines.shift()||'';
    const steps = lines.filter(l=>l.trim().length>4).slice(0,6);
    return { title: title.replace(/^[-*\d\.\s]+/,'').trim(), rationale: '', steps };
  }).filter(x=>x.title && x.steps.length>2);
}

async function handleMilestone(env, body) {
  const title = (body.title||'').toString().trim();
  if (!title) return json({ error: 'missing_title' }, 400);
  const prompt = `Milestone: ${title}\nReturn JSON {"definition":"","steps":["step1","step2"]} definition <=22 words, 5 specific execution steps.`;
  const data = await runModel(env, prompt);
  let definition = data.definition ? String(data.definition).trim() : '';
  let steps = Array.isArray(data.steps) ? data.steps.map(s=>String(s).trim()).filter(Boolean) : [];
  if (!steps.length && data._raw) {
    steps = data._raw.split(/\n|;|\. /).map(s=>s.replace(/^[-*\d\.\s]+/,'').trim()).filter(Boolean).slice(0,5);
  }
  return json({ definition, steps: steps.slice(0,7) });
}
