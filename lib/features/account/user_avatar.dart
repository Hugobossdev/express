import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/repositories/repositories.dart';
import '../../core/state/session_controller.dart';
import '../../theme.dart';

/// The customer's profile picture in a circle, or [fallback] (initials) when
/// there is none or it cannot load. The image comes from a short signed link
/// fetched once per picture; nothing is cached on disk by the app.
class UserAvatar extends StatefulWidget {
  const UserAvatar({super.key, required this.size, required this.fallback});

  final double size;
  final Widget fallback;

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  String? _fileId;
  Future<String?>? _url;

  @override
  Widget build(BuildContext context) {
    final fileId = context.select<SessionController, String?>(
      (s) => s.isAuthenticated ? s.user?.avatarFileId : null,
    );
    if (fileId != _fileId) {
      _fileId = fileId;
      _url = fileId == null
          ? null
          : context.read<AuthRepository>().fetchAvatarUrl().catchError(
              (Object _) => null,
            );
    }
    final circle = BoxDecoration(
      color: AppColors.surfaceSoft,
      shape: BoxShape.circle,
    );
    Widget plain() => Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: circle,
      child: widget.fallback,
    );
    if (_url == null) return plain();
    return FutureBuilder<String?>(
      future: _url,
      builder: (context, snapshot) {
        final url = snapshot.data;
        if (url == null) return plain();
        return Semantics(
          image: true,
          label: 'Photo de profil',
          child: ClipOval(
            child: Image.network(
              url,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => plain(),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : plain(),
            ),
          ),
        );
      },
    );
  }
}
