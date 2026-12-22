import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

bool sensitive(String path) {
  final name = path.split('/').last.toLowerCase();
  if ({'.env.example', '.env.sample', '.env.template'}.contains(name)) {
    return false;
  }
  return RegExp(r'^(\.attachments|\.scratch|\.signing|lock-sets)/')
          .hasMatch(path) ||
      RegExp(
        r'^\.env($|\.)|\.(p12|jks|keystore|pfx|p8|key|mobileprovision|provisionprofile)$|^(private.*|.*-private)\.pem$',
      ).hasMatch(name) ||
      RegExp(r'^mygym-([0-9]{10,}|[0-9a-f-]{36})\.(json|csv)$')
          .hasMatch(name) ||
      {
        'id_rsa',
        'id_ed25519',
        'key.properties',
        'training-sets-v1.json',
        'gym-options-v1.json',
        'today-plan.json',
        'gym-equipment.json',
        'before-import.json',
        'restore.pending',
      }.contains(name);
}

// Direct job/step references only. Local actions use the checked-out revision.
bool pinned(String yaml) {
  final uses = RegExp(
    r'''(?:^[ \t]*(?:-[ \t]*)?|[{,][ \t]*)["']?uses["']?\s*:\s*(.*)$''',
    multiLine: true,
  );
  for (final match in uses.allMatches(yaml)) {
    final ref = match[1]!
        .split(RegExp(r'[,}]'))
        .first
        .split('#')
        .first
        .trim()
        .replaceAll(RegExp('''["']'''), '');
    if (!ref.startsWith('./') &&
        !RegExp(r'^[^@\s]+@[0-9a-fA-F]{40}$').hasMatch(ref)) {
      return false;
    }
  }
  return true;
}

// Use Git's index for both names and content. Never print matching lines.
const markers =
    '-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY-----|'
    'gh[pousr]_[a-zA-Z0-9]{36,}|github_pat_[a-zA-Z0-9_]{80,}|'
    'AKIA[A-Z0-9]{16}|sk_live_[a-zA-Z0-9]{32,}';

String git(String root, List<String> args, {bool grep = false}) {
  final result = Process.runSync(
    'git',
    args,
    workingDirectory: root,
    environment: {'LC_ALL': 'C'},
  );
  if (result.exitCode != 0 && !(grep && result.exitCode == 1)) {
    fail('Git index check failed (${args.first}, exit ${result.exitCode})');
  }
  return result.stdout as String;
}

Iterable<String> secrets(String root) => git(root, [
  'grep',
  '--cached',
  '-IlzE',
  '-e',
  markers,
  '--',
], grep: true).split('\x00').where((path) => path.isNotEmpty);

void main() {
  test('Sensitive paths exclude sample config and normal resources', () {
    for (final path in [
      '.env',
      'app/.env.local',
      'ios/AuthKey.p8',
      'android/key.properties',
      'release.jks',
      'backup.p12',
      '.attachments/note.png',
      'training-sets-v1.json',
      'MyGym-1700000000000.csv',
      'MyGym-ABCDEF12-1234-5678-1234-123456789012.json',
    ]) {
      expect(sensitive(path), isTrue, reason: path);
    }
    for (final path in [
      '.env.example',
      'config/.env.sample',
      'public.pem',
      'assets/training.json',
      'lib/data_backup.dart',
      'assets/attachments/icon.png',
    ]) {
      expect(sensitive(path), isFalse, reason: path);
    }
  });
  test('Direct actions and reusable workflows require a commit SHA', () {
    final sha = 'a' * 40;
    expect(
      pinned('  - uses: owner/action@$sha # v1\n    uses: ./local'),
      isTrue,
    );
    expect(pinned('  - {uses: owner/action@v1}'), isFalse);
    for (final ref in ['main', 'v1', 'abc1234', '${sha}0']) {
      expect(pinned('  - uses: "owner/action@$ref"'), isFalse);
      expect(
        pinned('    uses: org/repo/.github/workflows/job.yml@$ref'),
        isFalse,
      );
    }
  });
  final checkout =
      FileSystemEntity.typeSync('.git') != FileSystemEntityType.notFound;
  test('Secret detection reads tracked content only', () {
    final root = Directory.systemTemp.createTempSync('index-check-');
    addTearDown(() => root.deleteSync(recursive: true));
    git(root.path, ['init', '-q']);
    final key = ['-----BEGIN', 'RSA PRIVATE', 'KEY-----'].join(' ');
    File('${root.path}/local').writeAsStringSync(key);
    File('${root.path}/safe').writeAsStringSync('ghp_example');
    File('${root.path}/token').writeAsStringSync('ghp_${"x" * 36}');
    File('${root.path}/key').writeAsStringSync(key);
    git(root.path, ['add', '-f', 'safe', 'token', 'key']);
    expect(secrets(root.path), unorderedEquals(['key', 'token']));
  }, skip: !checkout);
  test('Check tracked paths, secrets and workflow references', () {
    final paths = git('.', ['ls-files', '-z']).split('\x00');
    expect(paths.where(sensitive), isEmpty);
    expect(secrets('.'), isEmpty);
    for (final path in paths.where(
      (p) => RegExp(r'^\.github/workflows/[^/]+\.ya?ml$').hasMatch(p),
    )) {
      expect(pinned(git('.', ['show', ':$path'])), isTrue, reason: path);
    }
  }, skip: !checkout && Platform.environment['GITHUB_ACTIONS'] != 'true');
}
