// Serveur de démonstration pour les réviseurs d'Apple et de Google : un petit
// serveur Xtream qui ne contient que des films libres de la Blender Foundation
// (CC BY 3.0). À coller dans Supabase, « Edge Functions », sous le nom « demo »,
// avec « Verify JWT » fermé. Dans l'appli, l'adresse du serveur est
// https://<projet>.supabase.co/functions/v1/demo
//
// Variables : DEMO_UTILISATEUR, DEMO_MOT_DE_PASSE, et DEMO_VIDEOS, l'adresse du
// dossier où sont les fichiers.

const USER = Deno.env.get("DEMO_UTILISATEUR") ?? "";
const PASSWORD = Deno.env.get("DEMO_MOT_DE_PASSE") ?? "";
const VIDEOS = Deno.env.get("DEMO_VIDEOS") ?? "";

const PACKET = 188;

/** Donné d'avance à chaque connexion, pour que la lecture parte vite. */
const BURST_SECONDS = 8;

/** Supabase ferme une fonction après 150 s; l'appli se reconnecte sans couper. */
const MAX_MS = 140_000;

const CHANNELS = [
  { id: 1, name: "CA: Trivue Démo HD", file: "direct-hd.ts", seconds: 150 },
  { id: 2, name: "CA: Trivue Démo SD", file: "direct-sd.ts", seconds: 180 },
];

const CREDIT = "© Blender Foundation, licence Creative Commons BY 3.0. ";
const MOVIES = [
  {
    id: 11,
    name: "FR - Sintel (extrait) (2010)",
    file: "sintel.mkv",
    plot: "Une jeune femme parcourt le monde à la recherche du dragon qu’elle a élevé. ",
    duration: 240,
    genre: "Animation, Fantastique",
  },
  {
    id: 12,
    name: "EN - Tears of Steel (extrait) (2012)",
    file: "tears.mkv",
    plot: "À Amsterdam, un groupe tente de réparer le passé pour sauver l’avenir. ",
    duration: 180,
    genre: "Science-fiction",
  },
];

const json = (value: unknown) =>
  new Response(JSON.stringify(value), {
    headers: { "Content-Type": "application/json" },
  });

const base64 = (text: string) =>
  btoa(String.fromCharCode(...new TextEncoder().encode(text)));

/** Une émission par heure, pour que le guide ait toujours quelque chose. */
function guide(id: number, limit: number) {
  const hour = Math.floor(Date.now() / 3_600_000) * 3600;
  const titles = ["Sintel", "Hockey : Étoiles – Faucons", "Tears of Steel"];
  return Array.from({ length: Math.min(limit, 48) }, (_, i) => ({
    title: base64(titles[(hour / 3600 + i + id) % titles.length]),
    start_timestamp: `${hour + i * 3600}`,
    stop_timestamp: `${hour + (i + 1) * 3600}`,
  }));
}

function api(query: URLSearchParams): Response {
  if (query.get("username") !== USER || query.get("password") !== PASSWORD) {
    return json({ user_info: { auth: 0 } });
  }
  switch (query.get("action")) {
    case "get_live_categories":
      return json([{ category_id: "1", category_name: "Démonstration" }]);
    case "get_live_streams":
      return json(CHANNELS.map((c) => ({
        stream_id: c.id,
        name: c.name,
        category_id: "1",
      })));
    case "get_short_epg":
      return json({
        epg_listings: guide(
          Number(query.get("stream_id")),
          Number(query.get("limit") ?? 6),
        ),
      });
    case "get_vod_categories":
      return json([{ category_id: "2", category_name: "Films libres" }]);
    case "get_series_categories":
      return json([{ category_id: "3", category_name: "Séries libres" }]);
    case "get_vod_streams":
      return json(MOVIES.map((m) => ({
        stream_id: m.id,
        name: m.name,
        category_id: "2",
        container_extension: "mkv",
        added: "1700000000",
      })));
    case "get_vod_info": {
      const movie = MOVIES.find((m) => `${m.id}` === query.get("vod_id"));
      if (!movie) return json({ info: {} });
      return json({
        info: {
          plot: movie.plot + CREDIT,
          genre: movie.genre,
          duration_secs: movie.duration,
        },
        movie_data: { stream_id: movie.id, container_extension: "mkv" },
      });
    }
    case "get_series":
      return json([{
        series_id: 21,
        name: "FR - Les films libres",
        category_id: "3",
        plot: CREDIT,
        last_modified: "1700000000",
      }]);
    case "get_series_info":
      return json({
        info: { name: "Les films libres", plot: CREDIT, genre: "Animation" },
        episodes: {
          "1": MOVIES.map((m, i) => ({
            id: `${m.id}`,
            episode_num: i + 1,
            title: m.name.replace(/^.. - /, ""),
            container_extension: "mkv",
            info: { duration_secs: m.duration, plot: m.plot + CREDIT },
          })),
        },
      });
    default:
      return json({
        user_info: {
          auth: 1,
          status: "Active",
          max_connections: "5",
          active_cons: "0",
          exp_date: null,
        },
      });
  }
}

/** Le fichier en boucle, à la vitesse d'un vrai direct. */
async function live(channel: (typeof CHANNELS)[number], signal: AbortSignal) {
  const url = `${VIDEOS}/${channel.file}`;
  const head = await fetch(url, { method: "HEAD" });
  const size = Number(head.headers.get("Content-Length"));
  await head.body?.cancel();
  if (!head.ok || !size) return new Response(null, { status: 503 });
  const rate = size / channel.seconds;
  const align = (bytes: number) => Math.floor(bytes / PACKET) * PACKET;
  const began = Date.now();
  // Tout le monde regarde au même endroit : qui se reconnecte suit le direct.
  const start = align(((began / 1000) % channel.seconds) * rate);
  let at = Math.max(0, align(start - BURST_SECONDS * rate));
  let sent = 0;
  const burst = start - at;
  let reader: ReadableStreamDefaultReader<Uint8Array> | undefined;

  return new Response(
    new ReadableStream<Uint8Array>({
      async pull(controller) {
        try {
          const now = Date.now();
          if (signal.aborted || now - began > MAX_MS) {
            await reader?.cancel();
            return controller.close();
          }
          const early = sent - burst - ((now - began) / 1000) * rate;
          if (early > 0) {
            await new Promise((done) =>
              setTimeout(done, Math.min((early / rate) * 1000, 1000))
            );
          }
          if (!reader) {
            const part = await fetch(url, {
              headers: { Range: `bytes=${at}-` },
            });
            if (part.status !== 206) throw new Error("vidéo absente");
            reader = part.body!.getReader();
          }
          const { done, value } = await reader.read();
          if (done) {
            // Fin du fichier : on recommence au début.
            reader = undefined;
            at = 0;
            return controller.enqueue(new Uint8Array(0));
          }
          sent += value.length;
          controller.enqueue(value);
        } catch {
          controller.close();
        }
      },
      async cancel() {
        await reader?.cancel();
      },
    }, { highWaterMark: 0 }),
    { headers: { "Content-Type": "video/mp2t", "Cache-Control": "no-store" } },
  );
}

Deno.serve((request: Request) => {
  const url = new URL(request.url);
  const path = url.pathname.split("/").filter((s) => s && s !== "demo");
  if (!USER || !PASSWORD || !VIDEOS) {
    return new Response("Configuration manquante", { status: 503 });
  }
  if (path.at(-1) === "player_api.php") return api(url.searchParams);
  const [kind, user, password, name] = path.slice(-4);
  if (user !== USER || password !== PASSWORD) {
    return new Response(null, { status: 403 });
  }
  const id = Number(name?.split(".")[0]);
  if (kind === "live") {
    const channel = CHANNELS.find((c) => c.id === id);
    if (channel) return live(channel, request.signal);
  }
  if (kind === "movie" || kind === "series") {
    const movie = MOVIES.find((m) => m.id === id);
    if (movie) return Response.redirect(`${VIDEOS}/${movie.file}`, 302);
  }
  return new Response(null, { status: 404 });
});
