import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../style.dart';


class ClickGuard {
  static bool _locked = false;

  static void run(VoidCallback action, {Duration delay = const Duration(milliseconds: 500)}) {
    if (_locked) return;
    _locked = true;
    try {
      action();
    } finally {
      Timer(delay, () {
        _locked = false;
      });
    }
  }
}

class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bgUrl = SupabaseService.client.storage
        .from('assets')
        .getPublicUrl(AppImages.backgroundPath);
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary,
                  AppColors.background,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Image.network(
              bgUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.expand(),
              loadingBuilder: (context, widget, loadingProgress) {
                if (loadingProgress == null) return widget;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
        Positioned.fill(
          child: Container(
            color: Colors.black.withValues(alpha: 0.2),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassPage extends StatelessWidget {
  const GlassPage({super.key, required this.child, this.padTop = true});

  final Widget child;
  final bool padTop;

  @override
  Widget build(BuildContext context) {
    final topPadding = padTop
        ? MediaQuery.of(context).padding.top + kToolbarHeight
        : 0.0;
    return GlassBackground(
      child: Padding(
        padding: EdgeInsets.only(top: topPadding),
        child: child,
      ),
    );
  }
}


class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsets padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.leadingWidth,
    this.centerTitle = true,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget>? actions;
  final double? leadingWidth;
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: centerTitle,
      iconTheme: const IconThemeData(color: Colors.white),
      leading: leading,
      leadingWidth: leadingWidth,
      actions: actions,
      title: title,
      flexibleSpace: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.2),
                  Colors.white.withValues(alpha: 0.08),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(56);
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

void showErrorSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: Colors.white,
      content: Text(
        message,
        style: const TextStyle(color: Colors.black),
      ),
    ),
  );
}

class GlassTitlePill extends StatelessWidget {
  const GlassTitlePill({
    super.key,
    required this.text,
    this.style,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    this.borderRadius = 18,
  });

  final String text;
  final TextStyle? style;
  final EdgeInsets padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: borderRadius,
      padding: padding,
      child: Text(
        text,
        style: style ??
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.obscureText = false,
    this.controller,
    this.keyboardType,
  });

  final String label;
  final bool obscureText;
  final TextEditingController? controller;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }
}

class SimpleTopBar extends StatelessWidget implements PreferredSizeWidget {
  const SimpleTopBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.leadingIcon,
    this.trailing,
    this.onTitleTap,
  });

  final String title;
  final bool showBack;
  final IconData? leadingIcon;
  final Widget? trailing;
  final VoidCallback? onTitleTap;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.primary,
      automaticallyImplyLeading: false,
      leading: showBack
          ? IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            )
          : (leadingIcon == null
              ? null
              : IconButton(
                  icon: Icon(leadingIcon, color: Colors.white),
                  onPressed: () {},
                )),
      title: GestureDetector(
        onTap: onTitleTap,
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      centerTitle: true,
      actions: [
        if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: trailing),
          ),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(56);
}

class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: $value',
      style: const TextStyle(fontSize: 16),
    );
  }
}

class LiveDateTimeText extends StatefulWidget {
  const LiveDateTimeText({
    super.key,
    required this.label,
    required this.showDate,
    required this.showTime,
    this.style,
  });

  final String label;
  final bool showDate;
  final bool showTime;
  final TextStyle? style;

  @override
  State<LiveDateTimeText> createState() => _LiveDateTimeTextState();
}

class _LiveDateTimeTextState extends State<LiveDateTimeText> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _now = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatTime(DateTime date) {
    int hour = date.hour;
    final minutes = date.minute.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    if (hour == 0) hour = 12;
    if (hour > 12) hour -= 12;
    final suffix = isPm ? 'PM' : 'AM';
    return '$hour:$minutes $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (widget.showDate) {
      parts.add(_formatDate(_now));
    }
    if (widget.showTime) {
      parts.add(_formatTime(_now));
    }

    final text = widget.label.isEmpty
        ? parts.join(' ')
        : '${widget.label}: ${parts.join(' ')}';

    return Text(
      text,
      style: widget.style ?? const TextStyle(fontSize: 16),
    );
  }
}

class LiveDateTimeColumn extends StatelessWidget {
  const LiveDateTimeColumn({super.key, this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        LiveDateTimeText(
          label: '',
          showDate: true,
          showTime: false,
          style: style,
        ),
        LiveDateTimeText(
          label: '',
          showDate: false,
          showTime: true,
          style: style,
        ),
      ],
    );
  }
}

class WindowButton extends StatelessWidget {
  const WindowButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => ClickGuard.run(onTap),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF4BA5FF),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 6,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.black,
          ),
        ),
      ),
    );
  }
}

class ServingRow extends StatelessWidget {
  const ServingRow({super.key, required this.window, required this.code});

  final String window;
  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDDDDDD),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Column(
            children: [
              const Text('Window:'),
              Text(
                window,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Container(
            width: 1,
            height: 40,
            color: Colors.black45,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              code,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
