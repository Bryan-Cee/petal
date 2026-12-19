import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'journal.dart';

abstract interface class JournalStore {
  Future<Journal> load();
  Future<void> save(Journal journal);
}

class LocalStore implements JournalStore {
  static const _channel = MethodChannel('petal/storage');
  static const _keys = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
    aOptions: AndroidOptions(resetOnError: false),
  );
  static const _keyName = 'journal-key-v1';
  final _cipher = AesGcm.with256bits();
  final Future<Directory> Function() _directory;

  LocalStore({Future<Directory> Function()? directory})
    : _directory = directory ?? _journalDirectory;

  static Future<Directory> _journalDirectory() async =>
      Directory((await _channel.invokeMethod<String>('journalDirectory'))!);

  Future<File> _file() async => File('${(await _directory()).path}/petal.bin');

  Future<SecretKey> _key({required bool create}) async {
    final encoded = await _keys.read(key: _keyName);
    if (encoded != null) return SecretKey(base64Decode(encoded));
    if (!create) throw StateError('Missing journal key');
    final key = await _cipher.newSecretKey();
    final value = base64Encode(await key.extractBytes());
    await _keys.write(key: _keyName, value: value);
    if (await _keys.read(key: _keyName) != value) {
      throw StateError('Cannot store journal key');
    }
    return key;
  }

  @override
  Future<Journal> load() async {
    final file = await _file();
    if (!await file.exists()) return const Journal.empty();
    final box = SecretBox.fromConcatenation(
      await file.readAsBytes(),
      nonceLength: _cipher.nonceLength,
      macLength: _cipher.macAlgorithm.macLength,
    );
    final bytes = await _cipher.decrypt(
      box,
      secretKey: await _key(create: false),
    );
    return Journal.fromJson(jsonDecode(utf8.decode(bytes)));
  }

  @override
  Future<void> save(Journal journal) async {
    final file = await _file();
    final box = await _cipher.encrypt(
      utf8.encode(jsonEncode(journal)),
      secretKey: await _key(create: !await file.exists()),
    );
    final pending = File('${file.path}.pending');
    await pending.writeAsBytes(box.concatenation(), flush: true);
    await pending.rename(file.path);
  }
}
