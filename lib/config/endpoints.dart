// Configure external HTTP endpoints used by the app.
// For web preview, provide a full URL (e.g., Cloudflare Worker) via --dart-define.
// Example: --dart-define=PREVIEW_ENDPOINT=https://your-worker.workers.dev/preview
//
// To avoid committing a public endpoint into source control, the app prefers
// `--dart-define` at build time. If you want a default baked into the app,
// replace the empty string below with your Worker URL.

const String kPreviewEndpoint = String.fromEnvironment(
  'PREVIEW_ENDPOINT',
  defaultValue: '',
);

String? getPreviewEndpoint() {
  final v = kPreviewEndpoint.trim();
  return v.isEmpty ? null : v;
}
