const caseFileUrlMaxLength = 2048;

Uri? parseCaseFileUrl(String? value) {
  if (value == null ||
      value.length > caseFileUrlMaxLength ||
      !RegExp(
        r'^https://(?:[A-Za-z0-9.-]+|\[[0-9A-Fa-f:]+\])(?::[0-9]{1,5})?(?:[/?#][^\s]*)?$',
      ).hasMatch(value)) {
    return null;
  }
  final uri = Uri.tryParse(value);
  return uri != null && uri.host.isNotEmpty ? uri : null;
}
