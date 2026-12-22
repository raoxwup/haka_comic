import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:jiffy/jiffy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/network/http.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/common.dart';
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/utils/log.dart';
import 'package:haka_comic/utils/request/request.dart';
import 'package:haka_comic/widgets/button.dart';
import 'package:haka_comic/widgets/toast.dart';

class Register extends StatefulWidget {
  const Register({super.key, this.onRegister = register});

  final Future<void> Function(RegisterPayload) onRegister;

  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> with RequestMixin {
  final _random = Random.secure();
  final _nicknameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  Timer? _retryTimer;
  int _retrySeconds = 0;
  String _genderValue = 'm';

  String get _birthday => '${DateTime.now().year - 18}-01-01';

  late final _handler = widget.onRegister.useRequest(
    manual: true,
    onSuccess: (data, _) {
      if (!mounted) return;
      Log.i('Register success', '');
      Toast.show(message: '注册成功');
      context.pop();
    },
    onError: (e, _) {
      if (!mounted) return;
      Log.e('Register error', error: e);
      showSnackBar(
        e.toString().replaceFirst("email is already exist", "用户名已存在"),
      );
    },
  );

  late final _quickHandler = widget.onRegister.useRequest(
    manual: true,
    onSuccess: (_, payload) => _showCredentials(payload),
    onError: (_, _) => _scheduleRetry(),
  );

  bool get _loading =>
      _handler.state.loading ||
      _quickHandler.state.loading ||
      _retryTimer != null;

  void _scheduleRetry() {
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    _retrySeconds = (_retrySeconds * 2).clamp(1, 30);
    _retryTimer = Timer(Duration(seconds: _retrySeconds), () {
      _retryTimer = null;
      _quickRegister();
    });
  }

  void _quickRegister() {
    if (_loading || ModalRoute.isCurrentOf(context) != true) return;
    FocusScope.of(context).unfocus();
    final date = Jiffy.now().format(pattern: 'yyyyMMdd');
    String randomBase36(int length) {
      const alphabet = '0123456789abcdefghijklmnopqrstuvwxyz';
      return List.generate(
        length,
        (_) => alphabet[_random.nextInt(alphabet.length)],
      ).join();
    }

    _quickHandler.run(
      RegisterPayload(
        name: randomBase36(14),
        password: '${randomBase36(7)}${date}p',
        email: '${randomBase36(7)}${date}u',
        gender: 'bot',
        birthday: _birthday,
      ),
    );
  }

  Future<void> _showCredentials(RegisterPayload payload) async {
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    final usernameLine = '用户名：${payload.email}';
    final passwordLine = '密码：${payload.password}';
    final goToLogin = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          scrollable: true,
          title: const Text('注册成功'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('请截图保存用户名和密码，以免忘记。'),
              const SizedBox(height: 16),
              Text(usernameLine),
              const SizedBox(height: 8),
              Text(passwordLine),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: '$usernameLine\n$passwordLine'),
                );
                Toast.show(message: '已复制用户名和密码');
              },
              icon: const Icon(Icons.copy),
              label: const Text('复制'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('去登录'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || goToLogin != true) return;
    context.pop(LoginPayload(email: payload.email, password: payload.password));
  }

  void submit() {
    if (_loading) return;
    final nickname = _nicknameController.text;
    final username = _usernameController.text;
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final gender = _genderValue;

    if (nickname.isEmpty ||
        username.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        gender.isEmpty) {
      Toast.show(message: '请填写完整信息');
      return;
    }

    if (nickname.length < 2) {
      Toast.show(message: '昵称长度至少2个字符');
      return;
    }

    if (nickname.length > 50) {
      Toast.show(message: '昵称长度不能超过50个字符');
      return;
    }

    if (!RegExp(r'^[a-zA-Z0-9]+$').hasMatch(username)) {
      Toast.show(message: '用户名只能包含字母和数字');
      return;
    }

    if (password.length < 8) {
      Toast.show(message: '密码长度至少8个字符');
      return;
    }

    if (password != confirmPassword) {
      Toast.show(message: '两次密码不一致');
      return;
    }

    _handler.run(
      RegisterPayload(
        name: nickname,
        password: password,
        email: username,
        gender: gender,
        birthday: _birthday,
      ),
    );
  }

  @override
  List<RequestHandler> registerHandler() => [_handler, _quickHandler];

  @override
  void dispose() {
    _retryTimer?.cancel();
    _nicknameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void onGenderChange(String? value) {
    setState(() {
      _genderValue = value!;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('注册')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: '昵称',
                  border: OutlineInputBorder(),
                ),
                controller: _nicknameController,
              ),
              const SizedBox(height: 20),
              TextField(
                decoration: const InputDecoration(
                  labelText: '用户名',
                  border: OutlineInputBorder(),
                ),
                controller: _usernameController,
              ),
              const SizedBox(height: 20),
              TextField(
                decoration: const InputDecoration(
                  labelText: '密码',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                controller: _passwordController,
              ),
              const SizedBox(height: 20),
              TextField(
                decoration: const InputDecoration(
                  labelText: '确认密码',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                controller: _confirmPasswordController,
              ),
              const SizedBox(height: 20),
              RadioGroup(
                groupValue: _genderValue,
                onChanged: onGenderChange,
                child: Row(
                  children: [
                    Text('性别：', style: context.textTheme.titleMedium),
                    const SizedBox(width: 8),
                    const Radio(value: 'm'),
                    const Text('男'),
                    const SizedBox(width: 8),
                    const Radio(value: 'f'),
                    const Text('女'),
                    const SizedBox(width: 8),
                    const Radio(value: 'bot'),
                    const Text('机器人'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Button.filled(
                onPressed: _loading ? null : submit,
                isLoading: _handler.state.loading,
                child: const Text('注册'),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (_retryTimer != null)
                    Flexible(child: Text('注册失败，$_retrySeconds 秒后自动重试'))
                  else ...[
                    const Text('懒得填写或注册总失败？'),
                    Button.text(
                      onPressed: _loading ? null : _quickRegister,
                      isLoading: _quickHandler.state.loading,
                      child: const Text('一键注册'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
