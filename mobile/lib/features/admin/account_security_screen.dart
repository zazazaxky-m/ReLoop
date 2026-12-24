import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import 'admin_shell.dart';

/// What the password (and code) form is collecting proof for.
enum _ProofMode { enable, replace, disable }

/// MFA for ADMIN and SUPERADMIN accounts, the mobile counterpart of the web
/// MfaManager (components/security/MfaManager.tsx): turn it on, replace the
/// authenticator device, or turn it off. Every change needs the current
/// password; replacing or turning off also needs a code from the active
/// authenticator.
class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  bool _loading = true;
  String? _loadError;
  bool _mfaEnabled = false;

  _ProofMode? _proofMode;
  Map<String, dynamic>? _setup;
  bool _busy = false;
  String? _error;
  String? _notice;

  final _passwordCtrl = TextEditingController();
  final _currentCodeCtrl = TextEditingController();
  final _newCodeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _currentCodeCtrl.dispose();
    _newCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final res = await context.read<ApiClient>().get('/api/auth/mfa/status');
      final data = res.data as Map;
      if (!mounted) return;
      setState(() {
        _mfaEnabled = data['mfaEnabled'] == true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = ApiClient.getErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _startProof(_ProofMode mode) {
    _passwordCtrl.clear();
    _currentCodeCtrl.clear();
    setState(() {
      _proofMode = mode;
      _error = null;
      _notice = null;
    });
  }

  void _resetForms() {
    _passwordCtrl.clear();
    _currentCodeCtrl.clear();
    _newCodeCtrl.clear();
    _proofMode = null;
    _setup = null;
    _error = null;
  }

  static final _sixDigits = RegExp(r'^\d{6}$');

  /// Runs [request]; on success shows [onDone]'s message, on failure the
  /// server's error. Returns whether it succeeded.
  Future<bool> _run(Future<void> Function(ApiClient api) request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await request(context.read<ApiClient>());
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.getErrorMessage(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitProof() async {
    final mode = _proofMode!;
    final password = _passwordCtrl.text;
    final code = _currentCodeCtrl.text.trim();
    if (password.isEmpty) {
      setState(() => _error = 'Password saat ini wajib diisi');
      return;
    }
    if (mode != _ProofMode.enable && !_sixDigits.hasMatch(code)) {
      setState(() => _error = 'Kode MFA harus 6 digit');
      return;
    }

    if (mode == _ProofMode.disable) {
      String? message;
      final ok = await _run((api) async {
        final res = await api.post('/api/auth/mfa/disable', data: {'currentPassword': password, 'code': code});
        message = (res.data as Map?)?['message'] as String?;
      });
      if (!ok || !mounted) return;
      setState(() {
        _resetForms();
        _notice = message ?? 'MFA dinonaktifkan.';
      });
      await _loadStatus();
      return;
    }

    await _run((api) async {
      final res = await api.post('/api/auth/mfa/setup', data: {
        'currentPassword': password,
        if (mode == _ProofMode.replace) 'currentCode': code,
      });
      final setup = (res.data as Map).cast<String, dynamic>();
      if (mounted) {
        setState(() {
          _setup = setup;
          _proofMode = null;
          _passwordCtrl.clear();
          _currentCodeCtrl.clear();
        });
      }
    });
  }

  Future<void> _confirmSetup() async {
    final code = _newCodeCtrl.text.trim();
    if (!_sixDigits.hasMatch(code)) {
      setState(() => _error = 'Kode MFA harus 6 digit');
      return;
    }
    String? message;
    final ok = await _run((api) async {
      final res = await api.post('/api/auth/mfa/enable', data: {'code': code});
      message = (res.data as Map?)?['message'] as String?;
    });
    if (!ok || !mounted) return;
    setState(() {
      _resetForms();
      _notice = message ?? 'MFA diaktifkan.';
    });
    await _loadStatus();
  }

  Future<void> _cancelSetup() async {
    final ok = await _run((api) => api.delete('/api/auth/mfa/setup'));
    if (!ok || !mounted) return;
    setState(_resetForms);
  }

  Future<void> _copySecret(String secret) async {
    await Clipboard.setData(ClipboardData(text: secret));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kunci disalin')));
  }

  // coverage:ignore-start
  Future<void> _openAuthenticator(String url) async {
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada aplikasi authenticator. Scan QR atau salin kunci.')),
      );
    }
  }
  // coverage:ignore-end

  @override
  Widget build(BuildContext context) {
    return AdminShell(title: 'Keamanan Akun', child: _buildBody());
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
            const SizedBox(height: 12),
            Text(_loadError!, style: TextStyle(color: context.reloopMuted)),
            TextButton(onPressed: _loadStatus, child: const Text('Coba Lagi')),
          ],
        ),
      );
    }

    return PageListView(
      maxWidth: PageWidth.form,
      padding: const EdgeInsets.all(16),
      children: [
        _statusCard(),
        if (_notice != null) ...[
          const SizedBox(height: 12),
          _banner(_notice!, 'success'),
        ],
        const SizedBox(height: 12),
        if (_setup != null)
          _setupCard(_setup!)
        else if (_proofMode != null)
          _proofCard(_proofMode!)
        else
          _actionsCard(),
      ],
    );
  }

  Widget _statusCard() {
    final tone = context.reloopTone(_mfaEnabled ? 'success' : 'warning');
    return ReLoopCard(
      child: Row(
        children: [
          Icon(
            _mfaEnabled ? ReLoopIcons.accountSecurity : ReLoopIcons.securityAlert,
            color: tone.text,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _mfaEnabled ? 'MFA aktif' : 'MFA belum aktif',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: context.reloopForeground),
                ),
                const SizedBox(height: 4),
                Text(
                  _mfaEnabled
                      ? 'Login meminta kode dari aplikasi authenticator.'
                      : 'Aktifkan MFA agar login admin juga meminta kode dari aplikasi authenticator.',
                  style: TextStyle(fontSize: 13, color: context.reloopMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionsCard() {
    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _mfaEnabled
            ? [
                ReLoopButton(
                  label: 'Ganti perangkat',
                  icon: ReLoopIcons.device,
                  variant: ReLoopButtonVariant.outline,
                  onPressed: () => _startProof(_ProofMode.replace),
                ),
                const SizedBox(height: 8),
                ReLoopButton(
                  label: 'Nonaktifkan MFA',
                  icon: ReLoopIcons.unlock,
                  variant: ReLoopButtonVariant.danger,
                  onPressed: () => _startProof(_ProofMode.disable),
                ),
              ]
            : [
                ReLoopButton(
                  label: 'Aktifkan MFA',
                  icon: ReLoopIcons.accountSecurity,
                  onPressed: () => _startProof(_ProofMode.enable),
                ),
              ],
      ),
    );
  }

  Widget _proofCard(_ProofMode mode) {
    final needsCode = mode != _ProofMode.enable;
    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReLoopCardTitle(
            title: switch (mode) {
              _ProofMode.enable => 'Aktifkan MFA',
              _ProofMode.replace => 'Ganti perangkat authenticator',
              _ProofMode.disable => 'Nonaktifkan MFA',
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('mfa-password'),
            controller: _passwordCtrl,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password saat ini'),
          ),
          if (needsCode) ...[
            const SizedBox(height: 12),
            _codeField(const Key('mfa-current-code'), _currentCodeCtrl, 'Kode dari authenticator saat ini'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _banner(_error!, 'danger'),
          ],
          const SizedBox(height: 16),
          ReLoopButton(
            label: mode == _ProofMode.disable ? 'Nonaktifkan' : 'Lanjutkan',
            variant: mode == _ProofMode.disable ? ReLoopButtonVariant.danger : ReLoopButtonVariant.primary,
            isLoading: _busy,
            onPressed: _busy ? null : _submitProof,
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _busy ? null : () => setState(_resetForms),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }

  Widget _setupCard(Map<String, dynamic> setup) {
    final replacement = setup['replacement'] == true;
    final secret = setup['secret'] as String? ?? '';
    final otpauthUrl = setup['otpauthUrl'] as String?;
    final qr = _decodeDataUrl(setup['qrDataUrl'] as String?);

    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReLoopCardTitle(title: replacement ? 'Hubungkan perangkat baru' : 'Hubungkan aplikasi authenticator'),
          const SizedBox(height: 8),
          if (setup['message'] is String)
            Text(setup['message'] as String, style: TextStyle(fontSize: 13, color: context.reloopMuted)),
          if (qr != null) ...[
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                color: Colors.white,
                child: Image.memory(qr, width: 200, height: 200, gaplessPlayback: true),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text('Atau masukkan kunci ini secara manual:', style: TextStyle(fontSize: 12, color: context.reloopMuted)),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  secret,
                  style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, color: context.reloopForeground),
                ),
              ),
              IconButton(
                tooltip: 'Salin kunci',
                icon: const Icon(ReLoopIcons.copy, size: 20),
                onPressed: () => _copySecret(secret),
              ),
            ],
          ),
          if (otpauthUrl != null)
            TextButton.icon(
              onPressed: () => _openAuthenticator(otpauthUrl), // coverage:ignore-line
              icon: const Icon(ReLoopIcons.openExternal, size: 18),
              label: const Text('Buka di aplikasi authenticator'),
            ),
          const SizedBox(height: 8),
          _codeField(
            const Key('mfa-new-code'),
            _newCodeCtrl,
            replacement ? 'Kode dari perangkat baru' : 'Kode verifikasi',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _banner(_error!, 'danger'),
          ],
          const SizedBox(height: 16),
          ReLoopButton(
            label: replacement ? 'Konfirmasi penggantian' : 'Aktifkan MFA',
            isLoading: _busy,
            onPressed: _busy ? null : _confirmSetup,
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _busy ? null : _cancelSetup,
            child: const Text('Batalkan setup'),
          ),
        ],
      ),
    );
  }

  Widget _codeField(Key key, TextEditingController controller, String label) {
    return TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      decoration: InputDecoration(labelText: label, hintText: '123456'),
    );
  }

  Widget _banner(String text, String toneName) {
    final tone = context.reloopTone(toneName);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.border),
      ),
      child: Text(text, style: TextStyle(color: tone.text, fontSize: 13)),
    );
  }

  static Uint8List? _decodeDataUrl(String? dataUrl) {
    if (dataUrl == null) return null;
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }
}
