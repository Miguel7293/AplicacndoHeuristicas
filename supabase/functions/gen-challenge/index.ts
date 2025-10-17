import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    if (!GEMINI_API_KEY) return json({ error: "GEMINI_API_KEY is not set" }, 500);

    const body = await safeJson(req);
    const game_type: string = String(body.game_type ?? "typing");
    const lang_key: string = String(body.lang_key ?? "javascript");
    const difficulty: string = String(body.difficulty ?? "easy");
    const typing_mode: "text" | "code" = (body.typing_mode ?? "text") as any;

    const prompt = buildPrompt({ game_type, lang_key, difficulty, typing_mode });

    let payloadFromAI: Record<string, unknown> | null = null;
    try {
      // ⚠️ Corregido: Ahora llama a la función actualizada con los nombres de modelo 2.5
      payloadFromAI = await callGemini(prompt);
    } catch (e) {
      console.error("Gemini call failed:", e);
      // caeremos a fallback más abajo
    }

    const effective = payloadFromAI ?? localFallback({ game_type, lang_key, difficulty, typing_mode });

    const base = {
      game_type, lang_key, difficulty, typing_mode,
      _meta: {
        provider: payloadFromAI ? "gemini" : "fallback",
        ts: new Date().toISOString()
      }
    };

    return json({ ...base, ...effective });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});

/* ---------------- Gemini caller con multi-endpoint (ACTUALIZADO) ---------------- */

async function callGemini(prompt: string): Promise<Record<string, unknown>> {
  // Los modelos 1.5-flash ya no están disponibles. Usamos los modelos 2.5 estables.
  const modelsToTry = [
    "gemini-2.5-flash", // Modelo rápido, preferido por defecto
    // "gemini-2.5-pro", // Puedes añadir este si necesitas más potencia, pero es más lento
  ];

  const apiVersions = ["v1", "v1beta"];

  const body = JSON.stringify({
    contents: [{ role: "user", parts: [{ text: prompt }] }],
    // Siempre añadir la configuración para JSON si la respuesta esperada es JSON
    generationConfig: { 
      temperature: 0.7,
      responseMimeType: "application/json",
      // Opcional: responseSchema si quieres un JSON estricto
    },
  });

  for (const model of modelsToTry) {
    for (const version of apiVersions) {
        const url = `https://generativelanguage.googleapis.com/${version}/models/${model}:generateContent`;

        // Implementación simple de reintento con espera (backoff)
        for (let attempt = 0; attempt < 3; attempt++) {
            const res = await fetch(`${url}?key=${GEMINI_API_KEY}`, {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body,
            });

            if (res.ok) {
                const data = await res.json();
                const parts = data?.candidates?.[0]?.content?.parts ?? [];
                let text = "";
                for (const p of parts) if (typeof p?.text === "string") text += p.text;
                text = stripCodeFences(text || "{}");
        
                try {
                  return JSON.parse(text);
                } catch {
                  return { error: "invalid_json_from_model", raw: text };
                }
            }
            
            // Si hay un error, espera y reintenta
            if (attempt < 2) {
                await new Promise(resolve => setTimeout(resolve, Math.pow(2, attempt) * 1000));
            }
        }
    }
  }
  
  throw new Error("No Gemini endpoint worked after all attempts");
}

/* ---------------- utils (json, parse, prompts y fallback) --------- */

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function safeJson(req: Request): Promise<Record<string, unknown>> {
  try {
    const b = await req.json();
    return (isPlainObject(b) ? b : {}) as Record<string, unknown>;
  } catch {
    return {};
  }
}
function isPlainObject(x: unknown): x is Record<string, unknown> {
  return typeof x === "object" && x !== null && !Array.isArray(x);
}
function stripCodeFences(s: string): string {
  return s
    .replace(/^\s*```json\s*/i, "")
    .replace(/^\s*```\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();
}

function buildPrompt(input: {
  game_type: string; lang_key: string; difficulty: string; typing_mode: "text" | "code";
}): string {
  const { game_type, lang_key, difficulty, typing_mode } = input;

  if (game_type === "typing") {
    if (typing_mode === "text") {
      return `
Eres un generador de retos. Devuelve SOLO un JSON válido.
Genera un texto breve y natural en español para mecanografía.
Dificultad: ${difficulty}. Longitud objetivo: 40–80 palabras.
Formato:
{
  "title": "Título breve",
  "prompt": "Instrucción corta",
  "text": "Texto plano a tipear"
}`;
    } else {
      return `
Eres un generador de retos. Devuelve SOLO un JSON válido.
Genera un snippet de ${lang_key} para mecanografía de CÓDIGO.
Dificultad: ${difficulty}. 6–14 líneas. Tema: algoritmos clásicos.
Formato:
{
  "title": "Nombre del snippet",
  "prompt": "Instrucción corta",
  "starter_code": "Código a tipear",
  "language": "${lang_key}"
}`;
    }
  }

  if (game_type === "syntax_fixer") {
    return `
Devuelve SOLO un JSON válido.
Reto "Syntax Fixer" en ${lang_key} con 3–6 errores simples.
{
  "title": "...",
  "prompt": "Qué hay que corregir",
  "starter_code": "...",
  "solution_code": "...",
  "tests": ["test 1","test 2","test 3"]
}`;
  }

  if (game_type === "regex_safari") {
    return `
Devuelve SOLO un JSON válido.
Reto de expresiones regulares.
{
  "title": "...",
  "prompt": "Qué debe detectar/bloquear la regex",
  "positives": ["ej1","ej2"],
  "negatives": ["no1","no2"],
  "tips": ["pista 1","pista 2"]
}`;
  }

  if (game_type === "debug_hunt") {
    return `
Devuelve SOLO un JSON válido.
Reto de depuración con stacktrace y 4 opciones.
{
  "title": "...",
  "prompt": "Qué debe hacer el jugador",
  "stacktrace": "texto",
  "code": "snippet",
  "choices": [
    {"id":"A","text":"causa A"},
    {"id":"B","text":"causa B"},
    {"id":"C","text":"causa C"},
    {"id":"D","text":"causa D"}
  ],
  "answer": "B"
}`;
  }

  if (game_type === "git_cli") {
    return `
Devuelve SOLO un JSON válido.
Reto de CLI de Git: estado inicial + objetivo y 3–4 comandos.
{
  "title": "...",
  "state": "salida simulada",
  "goal": "meta a lograr",
  "options": ["cmd1","cmd2","cmd3"],
  "answer": "cmd2",
  "explanation": "por qué"
}`;
  }

  if (game_type === "sql_workshop") {
    return `
Devuelve SOLO un JSON válido.
Reto SQL con dataset pequeño (JSON) y solución.
{
  "title": "...",
  "prompt": "Qué consulta debe construir",
  "dataset": {
    "table": "employees",
    "rows": [
      {"id":1,"name":"Ana","department_id":10,"salary":1200},
      {"id":2,"name":"Luis","department_id":10,"salary":1500},
      {"id":3,"name":"Mía","department_id":20,"salary":1000}
    ]
  },
  "solution_sql": "SELECT ...",
  "hints": ["pista 1","pista 2"]
}`;
  }

  return `Devuelve SOLO un JSON válido con "title" y "prompt" para el juego "${game_type}".`;
}

/* -------------------- Fallback local (offline) --------------------- */

function localFallback(input: {
  game_type: string; lang_key: string; difficulty: string; typing_mode: "text" | "code";
}): Record<string, unknown> {
  const { game_type, lang_key, typing_mode } = input;

  if (game_type === "typing") {
    if (typing_mode === "text") {
      const texts = [
        "La práctica constante mejora la velocidad y la precisión al escribir. Mantén un ritmo cómodo y evita mirar el teclado.",
        "Aprender atajos acelera el trabajo diario. Respira, enfócate y corrige errores sin perder la calma.",
        "Escribe con postura cómoda. La concentración y la repetición construyen memoria muscular."
      ];
      const text = texts[Math.floor(Math.random() * texts.length)];
      return { title: "Texto de práctica", prompt: "Escribe exactamente el texto.", text };
    } else {
      const codeByLang: Record<string, string[]> = {
        javascript: [
`function linearSearch(arr, target){
  for (let i = 0; i < arr.length; i++){
    if (arr[i] === target) return i;
  }
  return -1;
}
console.log(linearSearch([2,5,7], 5));`,
`function factorial(n){
  let r = 1;
  for (let i = 2; i <= n; i++) r *= i;
  return r;
}
console.log(factorial(5));`
        ],
        python: [
`def linear_search(arr, target):
    for i, v in enumerate(arr):
        if v == target:
            return i
    return -1

print(linear_search([2,5,7], 5))`,
`def factorial(n: int) -> int:
    r = 1
    for i in range(2, n+1):
        r *= i
    return r

print(factorial(5))`
        ]
      };
      const pool = codeByLang[lang_key] ?? codeByLang["javascript"];
      const starter_code = pool[Math.floor(Math.random() * pool.length)];
      return { title: "Snippet de práctica", prompt: "Tipea el código tal cual.", starter_code, language: lang_key };
    }
  }

  if (game_type === "regex_safari") {
    return {
      title: "Emails simples",
      prompt: "Crea una regex que acepte emails básicos.",
      positives: ["user@example.com", "john.doe-1@domain.co", "a1@b.io"],
      negatives: ["foo@", "@bar.com", "a@b", "a b@c.com"],
      tips: ["Usa clases de caracteres y +", "Recuerda escapar el punto: \\. "]
    };
  }

  if (game_type === "syntax_fixer") {
    return {
      title: "Paréntesis y punto y coma",
      prompt: "Corrige la sintaxis para que compile.",
      starter_code: "function f(x { return x*2 }\nconsole.log(f(3))",
      solution_code: "function f(x) { return x*2; }\nconsole.log(f(3));",
      tests: ["f(3) => 6", "Sin errores de sintaxis"]
    };
  }

  // otros juegos omitidos por brevedad...
  return { title: "Reto local", prompt: "Generado sin IA." };
}
