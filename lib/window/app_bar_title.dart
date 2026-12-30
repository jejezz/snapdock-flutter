import 'package:flutter/material.dart';

import '../app_identity.dart';

/// 앱 바 왼쪽 끝의 앱 아이콘 (conventions/title-bar.md §3). 이름이 옆에 있으므로 화면 낭독기에는 숨긴다.
class AppBarIcon extends StatelessWidget {
  const AppBarIcon({super.key});

  @override
  Widget build(BuildContext context) => Image.asset(
    AppIdentity.iconAsset,
    width: 32,
    height: 32,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// 첫 화면 앱 바의 왼쪽: 앱 아이콘과 이름. 제목 표시줄의 제목을 숨기므로 이름은 여기에 보인다.
class AppBarTitle extends StatelessWidget {
  const AppBarTitle({super.key, this.name = AppIdentity.displayName});

  final String name;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const AppBarIcon(),
      const SizedBox(width: 10),
      Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
    ],
  );
}
