import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/myaaptha_api.dart';

class AdministratorAccessScreen extends StatefulWidget {
  const AdministratorAccessScreen(
      {super.key, required this.api, this.admin = false, this.onEnrolled});
  final MyAapthaApi api;
  final bool admin;
  final VoidCallback? onEnrolled;
  @override
  State<AdministratorAccessScreen> createState() => _AdministratorAccessState();
}

class _AdministratorAccessState extends State<AdministratorAccessScreen> {
  final account = TextEditingController(), code = TextEditingController();
  Map<String, dynamic>? status;
  List<dynamic> members = [];
  bool busy = false, done = false, allowed = false;
  String? error, notice, secret;
  @override
  void initState() {
    super.initState();
    run(load);
  }

  @override
  void dispose() {
    account.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> load() async {
    final session = await widget.api.sessionProfile();
    if (widget.admin) {
      if (session['role'] != 'ADMIN') {
        throw StateError('Administrator access required');
      }
      final values = await widget.api.administrators();
      if (mounted) {
        setState(() {
          members = values;
          allowed = true;
        });
      }
    } else {
      final value = await widget.api.administratorEnrollment();
      if (mounted) setState(() => status = value);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(widget.admin ? 'Administrators' : 'Admin setup'),
          actions: [
            IconButton(
                tooltip: 'Refresh',
                onPressed: busy ? null : () => run(load),
                icon: const Icon(Icons.refresh))
          ]),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (notice != null) Text(notice!),
        if (widget.admin && allowed) ...[
          const Text(
              'Invite an existing account. Phone verification and authenticator confirmation are required before Admin access is enabled.'),
          const SizedBox(height: 12),
          TextField(
              controller: account,
              maxLength: 254,
              decoration:
                  const InputDecoration(labelText: 'Username or email')),
          FilledButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                        await widget.api
                            .inviteAdministrator(account.text.trim());
                        account.clear();
                        await load();
                        if (mounted) {
                          setState(() => notice =
                              'Invitation saved. The user will see Admin setup.');
                        }
                      }),
              child: const Text('Invite administrator')),
          for (final member in members)
            Card(
                child: ListTile(
                    title: Text('${member['username']}'),
                    subtitle: Text(
                        '${member['email']}\n${member['role'] == 'ADMIN' ? 'Admin' : member['invitationStatus']}'),
                    trailing: member['role'] != 'ADMIN' &&
                            member['invitationStatus'] == 'PENDING'
                        ? IconButton(
                            tooltip: 'Cancel invitation',
                            icon: const Icon(Icons.cancel_outlined),
                            onPressed: busy
                                ? null
                                : () => run(() async {
                                      await widget.api
                                          .revokeAdministratorInvitation(
                                              member['userId'] as int);
                                      await load();
                                    }))
                        : null))
        ] else if (!widget.admin && done) ...[
          const Text(
              'Administrator enrollment complete. Sign in again with your authenticator code.'),
          FilledButton(
              onPressed: widget.onEnrolled,
              child: const Text('Sign in as administrator'))
        ] else if (!widget.admin && status != null) ...[
          if (status!['admin'] == true)
            const Text('Your account is already an administrator.')
          else if (status!['invited'] != true)
            const Text(
                'No active administrator invitation is assigned to this account.')
          else if (status!['phoneVerified'] != true &&
              status!['owner'] != true) ...[
            const Text(
                'Verify your phone before authenticator setup. Return here and refresh after verification.'),
            OutlinedButton(
                onPressed: () => launchUrl(
                    Uri.parse('${AppConfig.apiBaseUrl}/verify-phone'),
                    mode: LaunchMode.externalApplication),
                child: const Text('Open phone verification'))
          ] else ...[
            if (status!['owner'] == true)
              const Text(
                  'Owner access is authorized. Confirm your authenticator to enable Launch board and all administrator tools.'),
            const Text(
                'Add a time-based account in your authenticator app. Keep the setup key private.'),
            if (secret == null)
              FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            final value =
                                await widget.api.startAdministratorEnrollment();
                            if (mounted) {
                              setState(
                                  () => secret = value['secret'] as String);
                            }
                          }),
                  child: const Text('Get setup key'))
            else ...[
              const SizedBox(height: 16),
              Text('MyAaptha · ${status!['username']}'),
              SelectableText(secret!,
                  style: const TextStyle(fontFamily: 'monospace')),
              const Text('Time based · 6 digits · 30 seconds'),
              TextField(
                  controller: code,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  decoration:
                      const InputDecoration(labelText: 'Authenticator code')),
              FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            await widget.api
                                .completeAdministratorEnrollment(code.text);
                            code.clear();
                            if (mounted) {
                              setState(() {
                                secret = null;
                                done = true;
                              });
                            }
                          }),
                  child: Text(status!['owner'] == true
                      ? 'Confirm and enable owner access'
                      : 'Confirm and enable Admin'))
            ]
          ]
        ]
      ]));
}
