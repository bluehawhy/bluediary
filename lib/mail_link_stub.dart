// Native clients keep the numeric option until app links are configured.
const supportsMailLink = false;

class MailLink {
  bool listen(String? id, void Function(String) receive) => false;
  void reply(String state) {}
  void close() {}
}
