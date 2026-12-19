// RanitaxOS v2: video por hardware (VA-API) en LibreWolf: YouTube y Twitch gastan mucha menos CPU y batería.
// Firefox lo apaga solo si el controlador no sirve, así que en equipos sin VA-API no cambia nada.
pref("media.ffmpeg.vaapi.enabled", true);
pref("media.hardware-video-decoding.enabled", true);
pref("gfx.webrender.all", true);
