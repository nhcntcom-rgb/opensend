import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/nas_provider.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Configures copying received files to a NAS over WebDAV.
class NasPage extends StatefulWidget {
  const NasPage();

  @override
  State<NasPage> createState() => _NasPageState();
}

class _NasPageState extends State<NasPage> with Refena {
  final _urlController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _folderController = TextEditingController();
  bool _enabled = false;
  bool _allowSelfSigned = false;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) async {
      final config = ref.read(nasProvider).config;
      final password = await ref.notifier(nasProvider).readPassword();
      if (!mounted) {
        return;
      }
      setState(() {
        _urlController.text = config.url;
        _usernameController.text = config.username;
        _passwordController.text = password;
        _folderController.text = config.folder;
        _enabled = config.enabled;
        _allowSelfSigned = config.allowSelfSigned;
      });
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _folderController.dispose();
    super.dispose();
  }

  NasConfig _currentConfig() => NasConfig(
    enabled: _enabled,
    url: _urlController.text.trim(),
    username: _usernameController.text.trim(),
    folder: _folderController.text.trim(),
    allowSelfSigned: _allowSelfSigned,
  );

  Future<void> _run(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final message = await action();
      if (mounted) {
        setState(() {
          _message = message;
          _messageIsError = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = e is FormatException ? e.message : e.toString();
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch(nasProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.nas.title),
      ),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
        children: [
          Text(t.nas.help),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.nas.enabled),
            value: _enabled,
            onChanged: (b) => setState(() => _enabled = b),
          ),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.nas.url, hintText: t.nas.urlHint),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _usernameController,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.nas.username),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _passwordController,
            obscureText: true,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.nas.password),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _folderController,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.nas.folder),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.nas.allowSelfSigned),
            value: _allowSelfSigned,
            onChanged: (b) => setState(() => _allowSelfSigned = b),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await ref.notifier(nasProvider).testConnection(_currentConfig(), _passwordController.text);
                          return t.nas.testOk;
                        }),
                  child: Text(t.nas.test),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await ref.notifier(nasProvider).save(_currentConfig(), _passwordController.text);
                          return t.nas.saved;
                        }),
                  child: Text(t.nas.save),
                ),
              ),
            ],
          ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 15), child: LinearProgressIndicator()),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 15),
              child: Text(_message!, style: TextStyle(color: _messageIsError ? Theme.of(context).colorScheme.error : null)),
            ),
          if (state.lastResult != null)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(
                '${t.nas.lastResult}: ${state.lastResult}',
                style: TextStyle(color: state.lastResultIsError ? Theme.of(context).colorScheme.error : null),
              ),
            ),
        ],
      ),
    );
  }
}
