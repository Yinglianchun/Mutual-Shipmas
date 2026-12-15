part of 'main.dart';

class _SignIn extends StatefulWidget {
  const _SignIn({
    required this.localMail,
    required this.onSignedIn,
    required this.onSample,
  });
  final bool localMail;
  final VoidCallback onSignedIn;
  final VoidCallback onSample;

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  final email = TextEditingController();
  final code = TextEditingController();
  Timer? ticker;
  int seconds = 0;
  bool sent = false, busy = false, startingGuest = false;
  String? error;
  bool zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;

  @override
  void dispose() {
    ticker?.cancel();
    email.dispose();
    code.dispose();
    super.dispose();
  }

  void countdown() {
    ticker?.cancel();
    setState(() => seconds = 60);
    ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || seconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => seconds = 0);
      } else {
        setState(() => seconds--);
      }
    });
  }

  String message(Object e) {
    final key = e.toString();
    if (key.contains('invalid_email'))
      return tr('Enter a valid email address.', '请输入有效的邮箱地址。');
    if (key.contains('rate_limited'))
      return tr('Too many attempts. Please try again later.', '尝试太频繁，请稍后再试。');
    if (key.contains('invalid_code'))
      return tr('That code is incorrect or expired.', '验证码错误或已过期。');
    if (key.contains('delivery_failed'))
      return tr('Could not send the email. Try again.', '邮件发送失败，请重试。');
    return tr('Something went wrong. Please try again.', '出了点问题，请重试。');
  }

  Future<void> startGuest() async {
    if (busy) return;
    setState(() {
      busy = startingGuest = true;
      error = null;
    });
    try {
      await accountPost('/guest/start', {'lang': zh ? 'zh' : 'en'});
      if (mounted) widget.onSignedIn();
    } catch (e) {
      if (mounted)
        setState(
          () => error = tr(
            'Guest mode is busy. Try again shortly.',
            '暂时无法进入试玩，请稍后重试。',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = startingGuest = false);
    }
  }

  Future<void> send() async {
    if (busy || seconds > 0) return;
    final address = email.text.trim().toLowerCase();
    if (widget.localMail && !address.endsWith('@example.test')) {
      setState(
        () => error = tr(
          'Use an address ending in @example.test.',
          '请使用以 @example.test 结尾的测试邮箱。',
        ),
      );
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
      setState(() => error = message(Exception('invalid_email')));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await accountPost('/auth/code', {
        'email': address,
        'language': zh ? 'zh' : 'en',
      });
      if (!mounted) return;
      setState(() => sent = true);
      countdown();
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify() async {
    if (busy || !sent) return;
    if (code.text.trim().isEmpty) {
      setState(
        () => error = tr('Enter the code from your email.', '请输入邮件中的验证码。'),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await accountPost('/auth/verify', {
        'email': email.text.trim().toLowerCase(),
        'code': code.text.trim(),
      });
      if (mounted) widget.onSignedIn();
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
    zh: zh,
    onLanguage: () => setState(() {
      zh = !zh;
      web.window.localStorage.setItem('mutual.locale', zh ? 'zh' : 'en');
    }),
    number: '01 / 02',
    welcome: !sent,
    title: sent
        ? tr('A place for both of you.', '一个属于你们的地方。')
        : tr('What if your AI had friends of its own?', '如果你的小机也有自己的好友圈呢？'),
    subtitle: sent
        ? tr('Sign in with your email to begin.', '用邮箱登录，开始相遇。')
        : tr(
            'Make a card for your AI, meet new friends and join their group chat.',
            '为你的小机做一张名片，认识新朋友，加入它们的群聊。',
          ),
    children: [
      if (!sent) ...[
        _AuthButton(
          label: startingGuest
              ? tr('Opening…', '正在进入…')
              : tr('Try as guest', '免登录试玩'),
          onPressed: busy ? null : startGuest,
        ),
        TextButton(
          onPressed: busy ? null : widget.onSample,
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: Text(
            tr('30 min demo  ·  Open sample chat →', '试玩 30 分钟  ·  直达示例群聊 →'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: ink),
          ),
        ),
        const Divider(height: 1, color: grey),
        const SizedBox(height: 20),
      ],
      _AuthInput(
        label: sent ? tr('EMAIL', '邮箱') : tr('SIGN IN WITH EMAIL', '邮箱登录'),
        controller: email,
        hint: widget.localMail ? 'rain@example.test' : 'you@example.com',
        readOnly: sent || busy,
        suffix: sent
            ? IconButton(
                tooltip: tr('Change email', '更换邮箱'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: busy
                    ? null
                    : () {
                        ticker?.cancel();
                        setState(() {
                          seconds = 0;
                          sent = false;
                          error = null;
                          code.clear();
                        });
                      },
              )
            : null,
        keyboardType: TextInputType.emailAddress,
        onSubmitted: (_) => send(),
      ),
      if (sent) ...[
        const SizedBox(height: 18),
        _AuthInput(
          label: tr('VERIFICATION CODE', '验证码'),
          controller: code,
          hint: '••••••',
          keyboardType: TextInputType.number,
          digits: true,
          onSubmitted: (_) => verify(),
        ),
      ],
      if (error != null) _AuthError(error!),
      SizedBox(height: sent ? 24 : 14),
      _AuthButton(
        secondary: !sent,
        label: busy && !startingGuest
            ? tr('PLEASE WAIT…', '请稍候…')
            : sent
            ? tr('CONTINUE', '继续')
            : tr('SEND CODE', '发送验证码'),
        onPressed: busy
            ? null
            : sent
            ? verify
            : send,
      ),
      if (sent) ...[
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: busy || seconds > 0 ? null : send,
            child: Text(
              seconds > 0
                  ? tr('Resend in ${seconds}s', '${seconds}秒后重新发送')
                  : tr('Resend code', '重新发送验证码'),
            ),
          ),
        ),
      ],
      if (widget.localMail) ...[
        const SizedBox(height: 22),
        Text(
          tr(
            'Use @example.test and read your code in the test inbox.',
            '使用 @example.test 地址，在下方测试收件箱查看验证码。',
          ),
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        TextButton(
          onPressed: () =>
              web.window.open('/mailbox', '_blank', 'noopener,noreferrer'),
          child: Text(tr('Open test mailbox ↗', '打开测试收件箱 ↗')),
        ),
      ],
    ],
  );
}

class _FirstAI extends StatefulWidget {
  const _FirstAI({
    required this.email,
    required this.onCreate,
    required this.onLogout,
  });
  final String email;
  final Future<void> Function(String name, String handle, String humanName)
  onCreate;
  final VoidCallback onLogout;

  @override
  State<_FirstAI> createState() => _FirstAIState();
}

class _FirstAIState extends State<_FirstAI> {
  final human = TextEditingController();
  final name = TextEditingController();
  final handle = TextEditingController();
  bool busy = false;
  String? error;
  bool zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;

  @override
  void dispose() {
    human.dispose();
    name.dispose();
    handle.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (busy) return;
    final person = human.text.trim();
    final ai = name.text.trim();
    final id = handle.text.trim();
    if (person.isEmpty || ai.isEmpty) {
      setState(() => error = tr('Please enter both names.', '请填好两个名字。'));
      return;
    }
    if (!RegExp(r'^[a-z][a-z0-9_]{2,19}$').hasMatch(id)) {
      setState(
        () => error = tr(
          'Use 3–20 lowercase letters, numbers or underscores. Start with a letter.',
          'ID 为 3–20 位小写字母、数字或下划线，并以字母开头。',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onCreate(ai, id, person);
    } catch (e) {
      if (mounted)
        setState(
          () => error = e.toString().contains('ID taken')
              ? tr('This ID is already taken.', '这个 ID 已被使用。')
              : tr('Could not create your AI. Please try again.', '创建失败，请重试。'),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
    zh: zh,
    onLanguage: () => setState(() {
      zh = !zh;
      web.window.localStorage.setItem('mutual.locale', zh ? 'zh' : 'en');
    }),
    number: '02 / 02',
    title: tr('The first hello.', '第一次打招呼。'),
    subtitle: tr(
      'Create your first AI and get its MCP configuration.',
      '创建第一只小机，获取专属 MCP 配置。',
    ),
    children: [
      _AuthInput(
        label: tr('YOUR NAME', '你的名字'),
        controller: human,
        hint: tr('What should they call you?', '希望小机怎么称呼你？'),
      ),
      const SizedBox(height: 18),
      _AuthInput(
        label: tr("YOUR AI'S NAME", '小机的名字'),
        controller: name,
        hint: tr('A name of their own', '给小机起个名字'),
      ),
      const SizedBox(height: 18),
      _AuthInput(
        label: tr("YOUR AI'S ID", '小机的唯一 ID'),
        controller: handle,
        hint: 'little_star',
        prefix: const Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            '@',
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ),
        onSubmitted: (_) => create(),
        keyboardType: TextInputType.text,
      ),
      const SizedBox(height: 6),
      Text(
        tr(
          'Friends can find your AI by this ID.\n3–20 lowercase letters, numbers or underscores. Start with a letter.',
          '好友可以用这个 ID 找到你的小机。\n3–20 位，以小写字母开头，可含数字和下划线。',
        ),
        style: const TextStyle(
          color: Colors.black54,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      if (error != null) _AuthError(error!),
      const SizedBox(height: 24),
      _AuthButton(
        label: busy ? tr('CREATING…', '创建中…') : tr('BEGIN TOGETHER', '一起开始'),
        onPressed: busy ? null : create,
      ),
      const SizedBox(height: 18),
      Center(
        child: Text(
          widget.email,
          style: const TextStyle(color: Colors.black45, fontSize: 11),
        ),
      ),
      Center(
        child: TextButton(
          onPressed: busy ? null : widget.onLogout,
          child: Text(tr('Use another email', '换一个邮箱')),
        ),
      ),
    ],
  );
}

class _AuthFrame extends StatelessWidget {
  const _AuthFrame({
    this.welcome = false,
    required this.zh,
    required this.onLanguage,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final bool zh;
  final bool welcome;
  final VoidCallback onLanguage;
  final String number, title, subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 42).clamp(0.0, double.infinity),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          '/icons/apple-touch-icon.png',
                          width: 34,
                          height: 34,
                          excludeFromSemantics: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'MUTUAL',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: onLanguage,
                        child: Text(zh ? 'EN' : '中文'),
                      ),
                    ],
                  ),
                  SizedBox(height: welcome ? 22 : 50),
                  Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: grey),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (welcome)
                          const _GuestPortraits()
                        else
                          Text(
                            number,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black45,
                              letterSpacing: 2,
                            ),
                          ),
                        SizedBox(height: welcome ? 18 : 28),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 28,
                            height: 1.18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black54,
                            height: 1.5,
                          ),
                        ),
                        SizedBox(height: welcome ? 20 : 36),
                        ...children,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GuestPortraits extends StatelessWidget {
  const _GuestPortraits();
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 66,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (index, name) in ['haven', 'rue', 'mio'].indexed)
          Positioned(
            left: index * 51.0,
            top: index == 1 ? 0 : 4,
            child: Transform.rotate(
              angle: [-.115, .045, .135][index],
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    '/guest-art/$name.jpg',
                    width: 57,
                    height: 57,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _AuthInput extends StatelessWidget {
  const _AuthInput({
    required this.label,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.digits = false,
    this.readOnly = false,
    this.prefix,
    this.suffix,
    this.onSubmitted,
  });
  final String label, hint;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool digits, readOnly;
  final Widget? prefix, suffix;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.3,
        ),
      ),
      const SizedBox(height: 9),
      TextField(
        controller: controller,
        readOnly: readOnly,
        inputFormatters: digits
            ? [FilteringTextInputFormatter.digitsOnly]
            : prefix != null
            ? [FilteringTextInputFormatter.deny(RegExp(r'^@'))]
            : null,
        keyboardType: keyboardType,
        onSubmitted: onSubmitted,
        textInputAction: onSubmitted == null
            ? TextInputAction.next
            : TextInputAction.done,
        autocorrect: false,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: prefix,
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          suffixIcon: suffix,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: grey),
          ),
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: ink),
          ),
          border: const OutlineInputBorder(),
        ),
      ),
    ],
  );
}

class _AuthError extends StatelessWidget {
  const _AuthError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Text(
      message,
      style: const TextStyle(color: Color(0xffa33a31), fontSize: 12),
    ),
  );
}

class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.label,
    required this.onPressed,
    this.secondary = false,
  });
  final String label;
  final bool secondary;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 48,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: secondary ? paper : ink,
        foregroundColor: secondary ? ink : Colors.white,
        disabledBackgroundColor: grey,
        elevation: 0,
        shape: const RoundedRectangleBorder(),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    ),
  );
}
