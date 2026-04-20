enum AiOperation {
  none,
  rewrite,
  summarize,
  translate,
}

class AiComposeRequest {
  const AiComposeRequest({
    required this.text,
    this.operation = AiOperation.none,
  });

  final String text;
  final AiOperation operation;

  bool get shouldAutoRun => operation != AiOperation.none;
}
