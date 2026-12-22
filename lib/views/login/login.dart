import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/network/http.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/common.dart';
import 'package:haka_comic/utils/log.dart';
import 'package:haka_comic/utils/request/request.dart';
import 'package:haka_comic/widgets/button.dart';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> with RequestMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocusNode = FocusNode();

  late final handler = login.useRequest(
    manual: true,
    onSuccess: (data, params) {
      Log.i('Sign in success', data.toString());
      AppConf().email = params.email;
      AppConf().password = params.password;
      AppConf().token = data.token;
      context.go('/');
    },
    onError: (e, _) {
      Log.e('Sign in failed', error: e);
      showSnackBar(e.toString());
    },
  );

  @override
  List<RequestHandler> registerHandler() => [handler];

  bool _showPassword = false;

  void _login() {
    handler.run(
      LoginPayload(
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );
  }

  void _update(_) => setState(() {});

  Future<void> _openRegister() async {
    final credentials = await context.push<LoginPayload>('/register');
    if (!mounted || credentials == null) return;
    setState(() {
      _emailController.text = credentials.email;
      _passwordController.text = credentials.password;
      _showPassword = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _emailController.text = AppConf().email;
    _passwordController.text = AppConf().password;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Center(
              child: Column(
                spacing: 20,
                children: [
                  SizedBox(height: isDesktop ? 30 : 70),
                  Image.asset('assets/images/foreground.png', width: 180),
                  _buildLoginForm(),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: _buildSettingsMenu(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsMenu() {
    return MenuAnchor(
      builder: (context, controller, child) {
        return IconButton(
          tooltip: '设置',
          icon: const Icon(Icons.more_horiz),
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
        );
      },
      menuChildren: [
        MenuItemButton(
          style: MenuItemButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          onPressed: () => context.push('/api_settings'),
          child: const Text('线路切换'),
        ),
        MenuItemButton(
          style: MenuItemButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          onPressed: () => context.push('/proxy_settings'),
          child: const Text('代理设置'),
        ),
      ],
    );
  }

  Widget _buildLoginForm() {
    final password = _passwordController.text;
    final email = _emailController.text;
    final enable = password.isNotEmpty && email.isNotEmpty;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 375),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: '账号',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              onChanged: _update,
              onFieldSubmitted: (value) {
                _passwordFocusNode.requestFocus();
              },
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _passwordController,
              obscureText: !_showPassword,
              focusNode: _passwordFocusNode,
              decoration: InputDecoration(
                labelText: '密码',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: password.isNotEmpty
                    ? IconButton(
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      )
                    : null,
              ),
              onChanged: _update,
              onFieldSubmitted: (value) => enable ? _login() : null,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Button.filled(
                    onPressed: enable ? _login : null,
                    isLoading: handler.state.loading,
                    child: const Text('登录'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Text('没有账号？'),
                TextButton(onPressed: _openRegister, child: const Text('注册')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
