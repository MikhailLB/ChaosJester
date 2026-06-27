/// Which experience a returning launch should restore.
///
/// * [web]   — this install was routed to the portal (WebView) experience.
/// * [arcade] — this install was routed to the native jester game.
/// * [unset] — first launch, nothing decided yet.
enum RuntimeMode {
  web,
  arcade,
  unset;

  static RuntimeMode decode(String? raw) => switch (raw) {
        'web' => RuntimeMode.web,
        'arcade' => RuntimeMode.arcade,
        _ => RuntimeMode.unset,
      };

  String encode() => switch (this) {
        RuntimeMode.web => 'web',
        RuntimeMode.arcade => 'arcade',
        RuntimeMode.unset => 'unset',
      };
}
