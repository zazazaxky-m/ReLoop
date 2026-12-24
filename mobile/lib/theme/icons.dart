import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

/// The app's icons, named by what they stand for. One concept has one icon on
/// every screen, drawn in the same line style (Lucide) as the web dashboard.
abstract final class ReLoopIcons {
  // Places in the app
  static const IconData dashboard = LucideIcons.layout_dashboard;
  static const IconData menu = LucideIcons.layout_grid;
  static const IconData map = LucideIcons.map;
  static const IconData region = LucideIcons.globe;
  static const IconData location = LucideIcons.map_pin;
  static const IconData editLocation = LucideIcons.map_pin_pen;
  static const IconData scan = LucideIcons.scan_qr_code;
  static const IconData wallet = LucideIcons.wallet;
  static const IconData redemption = LucideIcons.banknote_arrow_down;
  static const IconData reconciliation = LucideIcons.scale;
  static const IconData report = LucideIcons.file_text;
  static const IconData audit = LucideIcons.scroll_text;
  static const IconData settings = LucideIcons.settings;
  static const IconData compliance = LucideIcons.clipboard_check;
  static const IconData accountSecurity = LucideIcons.shield_check;
  static const IconData securityAlert = LucideIcons.shield_exclamation_point;
  static const IconData notification = LucideIcons.bell;
  static const IconData notificationActive = LucideIcons.bell_ring;
  static const IconData theme = LucideIcons.sun_moon;

  // Things people work with
  static const IconData machine = LucideIcons.recycle;
  static const IconData fillLevel = LucideIcons.gauge;
  static const IconData pickup = LucideIcons.truck;
  static const IconData trip = LucideIcons.luggage;
  static const IconData trashBag = LucideIcons.shopping_bag;
  static const IconData wasteType = LucideIcons.tags;
  static const IconData item = LucideIcons.package;
  static const IconData campaign = LucideIcons.megaphone;
  static const IconData partner = LucideIcons.handshake;
  static const IconData organization = LucideIcons.building;
  static const IconData user = LucideIcons.user;
  static const IconData users = LucideIcons.users;
  static const IconData addUser = LucideIcons.user_plus;
  static const IconData role = LucideIcons.shield_user;
  static const IconData travelAgent = LucideIcons.id_card;
  static const IconData tourism = LucideIcons.tree_palm;
  static const IconData school = LucideIcons.graduation_cap;
  static const IconData reward = LucideIcons.coins;
  static const IconData receipt = LucideIcons.receipt;
  static const IconData total = LucideIcons.sigma;
  static const IconData bank = LucideIcons.landmark;
  static const IconData card = LucideIcons.credit_card;
  static const IconData account = LucideIcons.circle_user;

  // States
  static const IconData done = LucideIcons.circle_check;
  static const IconData cancel = LucideIcons.circle_x;
  static const IconData pending = LucideIcons.clock;
  static const IconData waiting = LucideIcons.hourglass;
  static const IconData warning = LucideIcons.triangle_exclamation_point;
  static const IconData error = LucideIcons.circle_exclamation_point;
  static const IconData info = LucideIcons.info;
  static const IconData blocked = LucideIcons.ban;
  static const IconData verified = LucideIcons.badge_check;
  static const IconData neutral = LucideIcons.circle_small;
  static const IconData online = LucideIcons.signal;
  static const IconData power = LucideIcons.power;
  static const IconData active = LucideIcons.zap;
  static const IconData maintenance = LucideIcons.wrench;
  static const IconData reserved = LucideIcons.bookmark;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData offline = LucideIcons.cloud_off;
  static const IconData noNetwork = LucideIcons.wifi_off;

  // Actions
  static const IconData add = LucideIcons.plus;
  static const IconData check = LucideIcons.check;
  static const IconData close = LucideIcons.x;
  static const IconData more = LucideIcons.ellipsis_vertical;
  static const IconData next = LucideIcons.chevron_right;
  static const IconData choose = LucideIcons.chevron_down;
  static const IconData collapse = LucideIcons.chevron_up;
  static const IconData copy = LucideIcons.copy;
  static const IconData delete = LucideIcons.trash;
  static const IconData download = LucideIcons.download;
  static const IconData edit = LucideIcons.pencil;
  static const IconData openExternal = LucideIcons.external_link;
  static const IconData refresh = LucideIcons.refresh_cw;
  static const IconData save = LucideIcons.save;
  static const IconData search = LucideIcons.search;
  static const IconData send = LucideIcons.send;
  static const IconData share = LucideIcons.share_2;
  static const IconData start = LucideIcons.play;
  static const IconData history = LucideIcons.rotate_ccw_clock;
  static const IconData logIn = LucideIcons.log_in;
  static const IconData logOut = LucideIcons.log_out;

  // Sign-in and devices
  static const IconData email = LucideIcons.mail;
  static const IconData emailSent = LucideIcons.mail_check;
  static const IconData phone = LucideIcons.phone;
  static const IconData lock = LucideIcons.lock;
  static const IconData unlock = LucideIcons.lock_open;
  static const IconData password = LucideIcons.key_round;
  static const IconData show = LucideIcons.eye;
  static const IconData hide = LucideIcons.eye_off;
  static const IconData fingerprint = LucideIcons.fingerprint_pattern;
  static const IconData face = LucideIcons.scan_face;
  static const IconData device = LucideIcons.smartphone;
  static const IconData keyboard = LucideIcons.keyboard;
  static const IconData camera = LucideIcons.camera;
  static const IconData cameraOff = LucideIcons.camera_off;
  static const IconData torchOn = LucideIcons.flashlight;
  static const IconData torchOff = LucideIcons.flashlight_off;
  static const IconData chamber = LucideIcons.box;
  static const IconData conveyor = LucideIcons.move_horizontal;
  static const IconData compactor = LucideIcons.chevrons_down_up;

  /// Icon for a campaign type, as sent by the API.
  static IconData campaignType(String? type) => switch (type) {
        'TRASH_BAG' => trashBag,
        'EVENT' => calendar,
        'SCHOOL_PROGRAM' => school,
        'TOURISM_PROGRAM' => tourism,
        _ => machine,
      };
}
