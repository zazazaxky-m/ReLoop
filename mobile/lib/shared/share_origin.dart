import 'package:flutter/widgets.dart';

/// Where [button] is on the screen, for the `sharePositionOrigin` of a share
/// sheet. An iPad opens the sheet next to it, and refuses to open without it or
/// when it leaves the screen. Read it before anything asynchronous: the button
/// may be gone afterwards.
Rect shareOrigin(BuildContext button) {
  final box = button.findRenderObject()! as RenderBox;
  return (box.localToGlobal(Offset.zero) & box.size).intersect(Offset.zero & MediaQuery.sizeOf(button));
}
