import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';

const port = Number(process.env.PORT || 3000);
const hasFlutterApp = fs.existsSync(path.resolve('flutter_app/pubspec.yaml'));

const html = `<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>SmartFit Wellness — Flutter Mobile App</title>
    <style>
      * { box-sizing: border-box; margin: 0; padding: 0; }
      body {
        min-height: 100vh;
        display: flex;
        align-items: center;
        justify-content: center;
        padding: 24px;
        background: linear-gradient(180deg, #211B1A 0%, #1A1413 100%);
        color: #E8D8CE;
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      }
      .card {
        width: 100%;
        max-width: 440px;
        padding: 28px 24px;
        border-radius: 22px;
        background: #261E1C;
        border: 1px solid #3A2D2B;
        box-shadow: 0 20px 44px rgba(0, 0, 0, 0.45);
      }
      .badge {
        display: inline-block;
        padding: 5px 12px;
        border-radius: 999px;
        background: #382A28;
        border: 1px solid #60433D;
        color: #C1A094;
        font-size: 12px;
        font-weight: 600;
        margin-bottom: 16px;
      }
      h1 {
        font-size: 22px;
        font-weight: 700;
        color: #F5ECE6;
        margin-bottom: 8px;
      }
      p {
        font-size: 14px;
        line-height: 1.5;
        color: #B8A39B;
        margin-bottom: 18px;
      }
      pre {
        padding: 14px;
        border-radius: 14px;
        background: #1A1413;
        border: 1px solid #3A2D2B;
        color: #E8D8CE;
        font-size: 12.5px;
        line-height: 1.6;
        overflow-x: auto;
      }
    </style>
  </head>
  <body>
    <main class="card">
      <div class="badge">Flutter Mobile Project · Android &amp; iOS</div>
      <h1>SmartFit Wellness</h1>
      <p>
        This repository hosts the native Flutter mobile application inside
        <code>flutter_app/</code> (${hasFlutterApp ? 'ready' : 'missing pubspec.yaml'}).
        Run it locally with the Flutter SDK on an Android or iOS device/emulator:
      </p>
      <pre>cd flutter_app
flutter pub get
flutter run</pre>
    </main>
  </body>
</html>
`;

const server = http.createServer((req, res) => {
  if (req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true }));
    return;
  }
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
  res.end(html);
});

server.listen(port, '0.0.0.0', () => {
  console.log(`SmartFit Wellness preview server listening on port ${port}`);
});
