class ServerStatus {
  ServerStatus({required this.http, this.imap = .nodata, this.smtp = .nodata});
  final StatusTypes http;
  final StatusTypes imap;
  final StatusTypes smtp;

  ServerStatus fromJson(Map<String, dynamic> json) => ServerStatus(
    http: statusTypeFromNumber(json['http'] as int?),
    imap: statusTypeFromNumber(json['imap'] as int?),
    smtp: statusTypeFromNumber(json['smtp'] as int?),
  );
}

StatusTypes statusTypeFromNumber(int? number) {
  if (number == 0) {
    return StatusTypes.ok;
  } else if (number == 1) {
    return StatusTypes.error;
  } else if (number == 2) {
    return StatusTypes.wrongArgument;
  } else if (number == 3) {
    return StatusTypes.wrongFunction;
  } else if (number == 4) {
    return StatusTypes.noRights;
  } else if (number == 5) {
    return StatusTypes.notInstalled;
  } else if (number == 6) {
    return StatusTypes.notConfigured;
  } else if (number == 7) {
    return StatusTypes.off;
  } else {
    throw Exception('wrong status');
  }
}

enum StatusTypes {
  ok,
  error,
  wrongArgument,
  wrongFunction,
  noRights,
  notInstalled,
  notConfigured,
  off,
  nodata,
}
