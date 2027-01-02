import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:jcore/jux.dart';

/// Inherited window scope providing localization catalog and formatter.
///
/// Place above the Navigator or pass to overlays so dialogs and menus
/// update on locale changes. Keeps locale and pack revisions out of
/// widget identity.
class JuxLocalizationScope extends InheritedWidget {
  JuxLocalizationScope({
    super.key,
    required this.appKey,
    List<MessagePack> runtimePacks = const [],
    List<MessagePack> bundledPacks = const [],
    this.formatter = const JuxFormatter(),
    required super.child,
  }) : runtimePacks = List.unmodifiable(runtimePacks),
       bundledPacks = List.unmodifiable(bundledPacks);

  final JuxFormatter formatter;

  /// Application key for catalog scope.
  final String appKey;

  /// Runtime-loaded message packs (highest priority).
  final List<MessagePack> runtimePacks;

  /// Bundled message packs (fallback after runtime).
  final List<MessagePack> bundledPacks;

  /// Get the nearest localization scope, or null if none exists.
  static JuxLocalizationScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<JuxLocalizationScope>();
  }

  /// Get the nearest localization scope, or defaults if none exists.
  static JuxLocalizationScope of(BuildContext context) {
    return maybeOf(context) ?? _defaultScope;
  }

  static String localeOf(BuildContext context) => normalizeLocale(
    Localizations.maybeLocaleOf(context)?.toLanguageTag() ?? 'en',
  );

  @override
  bool updateShouldNotify(JuxLocalizationScope oldWidget) {
    // Compare pack lists by identity, not content
    // This keeps locale and pack revisions out of widget identity
    return formatter != oldWidget.formatter ||
        !identical(runtimePacks, oldWidget.runtimePacks) ||
        !identical(bundledPacks, oldWidget.bundledPacks) ||
        appKey != oldWidget.appKey;
  }
}

// Default bundled message packs for shared strings.
final _defaultScope = JuxLocalizationScope(
  appKey: 'default',
  child: const SizedBox.shrink(),
);

// Shared defaults are separate so they cannot override metadata labels.
final defaultMessages = List<MessagePack>.unmodifiable([
  MessagePack.fromJson({
    'locale': 'en',
    'messages': {
      // Field states
      'field.required': 'Required',

      'field.error': 'Error',
      'field.retry': 'Retry',
      'field.choose': 'Choose {field}',
      'field.loadFailed': 'Could not load {field}.',
      'field.loading': 'Loading {field}…',
      'validation.choose': 'Choose {field}.',
      'type.apply': 'Use type',
      'type.pending': 'Pending',
      'layout.resizePanels': 'Resize {first} and {second}',
      'collection.list': 'List',
      'collection.grid': 'Grid',
      'collection.table': 'Table',
      'collection.carousel': 'Carousel',
      'collection.previousItems': 'Previous items',
      'collection.nextItems': 'Next items',
      'collection.changeView': 'Change view',
      'collection.autoView': 'Auto',
      'collection.search': 'Search',
      'collection.allFields': 'All fields',
      'collection.filter': 'Filter',
      'collection.clearFilter': 'Clear filter',
      'collection.sort': 'Sort',
      'collection.defaultOrder': 'Default order',
      'collection.ascending': 'Ascending',
      'collection.descending': 'Descending',
      'collection.noMatches': 'No matches',

      // Common actions
      'command.save': 'Save',
      'command.cancel': 'Cancel',
      'command.delete': 'Delete',
      'command.close': 'Close',
      'command.ok': 'OK',

      // Selector states
      'selector.noMatch': 'No matches',
      'selector.searching': 'Searching...',
      'selector.selectOne': 'Select one',
      'selector.selected': '{count} selected',

      // Validation messages
      'validation.enterName': 'Enter a name.',
      'validation.enterField': 'Enter {field}.',
      'validation.enterValidJson': 'Enter valid JSON.',
      'validation.enterPositiveIds': 'Enter an array of positive IDs.',
      'validation.enterJsonObject': 'Enter a JSON object.',
      'validation.enterInt64': 'Enter a signed 64-bit integer.',
      'validation.enterDecimal': 'Enter a decimal number.',
      'validation.enterWholeNumber': 'Enter a whole number.',
      'validation.chooseType': 'Choose a type.',
      'validation.chooseTarget': 'Choose a target.',
      'validation.chooseValidType': 'Choose a valid type.',

      // Target kind options
      'option.targetKind.system': 'System',
      'option.targetKind.table': 'Table',
      'option.targetKind.model': 'Model',

      // Auxiliary source messages
      'source.loadFailed': 'Could not load related records.',
      'source.retry': 'Retry',
      'source.noRecords': 'No related records',
      'source.mayBeTruncated': 'Results may be incomplete.',

      // Change password dialog
      'password.title': 'Change password',
      'password.currentLabel': 'Current password',
      'password.newLabel': 'New password',
      'password.confirmLabel': 'Confirm new password',
      'password.errorEnterCurrent': 'Enter your current password.',
      'password.errorLength':
          'Use at least 8 characters and at most 72 UTF-8 bytes.',
      'password.errorMismatch': 'Passwords do not match.',
      'password.errorFailed': 'Could not change password.',
      'password.saving': 'Saving…',
      'password.change': 'Change password',

      // Workspace navigation and dialogs
      'workspace.unsavedChanges': 'Unsaved changes',
      'workspace.confirmDiscardChanges': 'Discard your changes?',
      'workspace.confirmSignOutDiscard':
          'Sign out and discard all unsaved changes?',
      'drawer.workspace': 'Workspace',
      'drawer.navigation': 'Navigation',
      'workspace.settings': 'Workspace settings',
      'workspace.dockSettings': 'Dock settings',
      'drawer.account': 'Account',
      'drawer.application': 'Application',
      'workspace.domain': 'Change domain',
      'drawer.notifications': 'Notifications',
      'workspace.noNotifications': 'No notifications',
      'workspace.signOut': 'Sign out',
      'workspace.discard': 'Discard',
      'workspace.noActions': 'No available actions',
    },
  }),
  MessagePack.fromJson({
    'locale': 'my',
    'messages': {
      'field.required': 'လိုအပ်သည်',
      'field.error': 'အမှား',
      'field.retry': 'ထပ်မံကြိုးစားရန်',
      'field.choose': '{field} ကိုရွေးပါ',
      'field.loadFailed': '{field} ကို ဖွင့်၍မရပါ။',
      'field.loading': '{field} ကို ဖွင့်နေသည်…',
      'validation.choose': '{field} ကိုရွေးပါ။',
      'type.apply': 'အမျိုးအစားကို အသုံးပြုရန်',
      'type.pending': 'စောင့်ဆိုင်းနေသည်',
      'layout.resizePanels': '{first} နှင့် {second} ကို အရွယ်အစားပြောင်းရန်',
      'collection.list': 'စာရင်း',
      'collection.grid': 'ဇယားကွက်',
      'collection.table': 'ဇယား',
      'collection.carousel': 'အလျားလိုက်စာရင်း',
      'collection.previousItems': 'ရှေ့အရာများ',
      'collection.nextItems': 'နောက်အရာများ',
      'collection.changeView': 'ပြသပုံပြောင်းရန်',
      'collection.autoView': 'အလိုအလျောက်',
      'collection.search': 'ရှာဖွေရန်',
      'collection.allFields': 'အကွက်အားလုံး',
      'collection.filter': 'စစ်ထုတ်ရန်',
      'collection.clearFilter': 'စစ်ထုတ်မှုကို ရှင်းရန်',
      'collection.sort': 'စီရန်',
      'collection.defaultOrder': 'မူလအစီအစဉ်',
      'collection.ascending': 'ငယ်စဉ်ကြီးလိုက်',
      'collection.descending': 'ကြီးစဉ်ငယ်လိုက်',
      'collection.noMatches': 'ကိုက်ညီမှု မရှိပါ',
      'command.save': 'သိမ်းရန်',
      'command.cancel': 'မလုပ်တော့ပါ',
      'command.delete': 'ဖျက်ရန်',
      'command.close': 'ပိတ်ရန်',
      'command.ok': 'အိုကေ',
      'selector.noMatch': 'ကိုက်ညီမှု မရှိပါ',
      'selector.searching': 'ရှာဖွေနေသည်…',
      'selector.selectOne': 'တစ်ခုရွေးပါ',
      'selector.selected': '{count} ခု ရွေးထားသည်',
      'validation.enterName': 'အမည်ထည့်ပါ။',
      'validation.enterField': '{field} ထည့်ပါ။',
      'validation.enterValidJson': 'မှန်ကန်သော JSON ထည့်ပါ။',
      'validation.enterPositiveIds': 'အပေါင်းကိန်း ID များပါသော စာရင်းထည့်ပါ။',
      'validation.enterJsonObject': 'JSON object တစ်ခု ထည့်ပါ။',
      'validation.enterInt64':
          'အပေါင်း သို့မဟုတ် အနုတ် 64-bit ကိန်းပြည့် ထည့်ပါ။',
      'validation.enterDecimal': 'ဒဿမကိန်း ထည့်ပါ။',
      'validation.enterWholeNumber': 'ကိန်းပြည့် ထည့်ပါ။',
      'validation.chooseType': 'အမျိုးအစားရွေးပါ။',
      'validation.chooseTarget': 'ပစ်မှတ်ရွေးပါ။',
      'validation.chooseValidType': 'မှန်ကန်သော အမျိုးအစားရွေးပါ။',
      'option.targetKind.system': 'စနစ်',
      'option.targetKind.table': 'ဇယား',
      'option.targetKind.model': 'မော်ဒယ်',
      'source.loadFailed': 'ဆက်စပ်မှတ်တမ်းများကို ဖွင့်၍မရပါ။',
      'source.retry': 'ထပ်မံကြိုးစားရန်',
      'source.noRecords': 'ဆက်စပ်မှတ်တမ်း မရှိပါ',
      'source.mayBeTruncated': 'ရလဒ်များ မပြည့်စုံနိုင်ပါ။',
      'password.title': 'စကားဝှက်ပြောင်းရန်',
      'password.currentLabel': 'လက်ရှိစကားဝှက်',
      'password.newLabel': 'စကားဝှက်အသစ်',
      'password.confirmLabel': 'စကားဝှက်အသစ်ကို အတည်ပြုပါ',
      'password.errorEnterCurrent': 'လက်ရှိစကားဝှက် ထည့်ပါ။',
      'password.errorLength':
          'အနည်းဆုံး စာလုံး ၈ လုံးနှင့် UTF-8 byte ၇၂ ခုအထိ အသုံးပြုပါ။',
      'password.errorMismatch': 'စကားဝှက်များ မကိုက်ညီပါ။',
      'password.errorFailed': 'စကားဝှက်ကို ပြောင်း၍မရပါ။',
      'password.saving': 'သိမ်းဆည်းနေသည်…',
      'password.change': 'စကားဝှက်ပြောင်းရန်',
      'workspace.unsavedChanges': 'မသိမ်းရသေးသော ပြောင်းလဲမှုများ',
      'workspace.confirmDiscardChanges': 'ပြောင်းလဲမှုများကို ပယ်ဖျက်မလား။',
      'workspace.confirmSignOutDiscard':
          'ထွက်ပြီး မသိမ်းရသေးသော ပြောင်းလဲမှုအားလုံးကို ပယ်ဖျက်မလား။',
      'drawer.workspace': 'အလုပ်နေရာ',
      'drawer.navigation': 'လမ်းညွှန်',
      'workspace.settings': 'အလုပ်နေရာ ဆက်တင်များ',
      'workspace.dockSettings': 'Dock ဆက်တင်များ',
      'drawer.account': 'အကောင့်',
      'drawer.application': 'အပလီကေးရှင်း',
      'workspace.domain': 'ဒိုမိန်းပြောင်းရန်',
      'drawer.notifications': 'အသိပေးချက်များ',
      'workspace.noNotifications': 'အသိပေးချက် မရှိပါ',
      'workspace.signOut': 'ထွက်ရန်',
      'workspace.discard': 'ပယ်ဖျက်ရန်',
      'workspace.noActions': 'လုပ်ဆောင်နိုင်သော အရာမရှိပါ',
    },
  }),
  MessagePack.fromJson({
    'locale': 'zh',
    'messages': {
      'field.required': '必填',
      'field.error': '错误',
      'field.retry': '重试',
      'field.choose': '选择{field}',
      'field.loadFailed': '无法加载{field}。',
      'field.loading': '正在加载{field}…',
      'validation.choose': '请选择{field}。',
      'type.apply': '使用类型',
      'type.pending': '待处理',
      'layout.resizePanels': '调整{first}和{second}的大小',
      'collection.list': '列表',
      'collection.grid': '网格',
      'collection.table': '表格',
      'collection.carousel': '轮播列表',
      'collection.previousItems': '上一组',
      'collection.nextItems': '下一组',
      'collection.changeView': '切换视图',
      'collection.autoView': '自动',
      'collection.search': '搜索',
      'collection.allFields': '所有字段',
      'collection.filter': '筛选',
      'collection.clearFilter': '清除筛选',
      'collection.sort': '排序',
      'collection.defaultOrder': '默认顺序',
      'collection.ascending': '升序',
      'collection.descending': '降序',
      'collection.noMatches': '没有匹配项',
      'command.save': '保存',
      'command.cancel': '取消',
      'command.delete': '删除',
      'command.close': '关闭',
      'command.ok': '确定',
      'selector.noMatch': '没有匹配项',
      'selector.searching': '正在搜索…',
      'selector.selectOne': '请选择一项',
      'selector.selected': '已选择{count}项',
      'validation.enterName': '请输入名称。',
      'validation.enterField': '请输入{field}。',
      'validation.enterValidJson': '请输入有效的 JSON。',
      'validation.enterPositiveIds': '请输入由正数 ID 组成的数组。',
      'validation.enterJsonObject': '请输入 JSON 对象。',
      'validation.enterInt64': '请输入有符号 64 位整数。',
      'validation.enterDecimal': '请输入小数。',
      'validation.enterWholeNumber': '请输入整数。',
      'validation.chooseType': '请选择类型。',
      'validation.chooseTarget': '请选择目标。',
      'validation.chooseValidType': '请选择有效类型。',
      'option.targetKind.system': '系统',
      'option.targetKind.table': '表格',
      'option.targetKind.model': '模型',
      'source.loadFailed': '无法加载关联记录。',
      'source.retry': '重试',
      'source.noRecords': '没有关联记录',
      'source.mayBeTruncated': '结果可能不完整。',
      'password.title': '更改密码',
      'password.currentLabel': '当前密码',
      'password.newLabel': '新密码',
      'password.confirmLabel': '确认新密码',
      'password.errorEnterCurrent': '请输入当前密码。',
      'password.errorLength': '至少使用 8 个字符，且最多 72 个 UTF-8 字节。',
      'password.errorMismatch': '两次输入的密码不一致。',
      'password.errorFailed': '无法更改密码。',
      'password.saving': '正在保存…',
      'password.change': '更改密码',
      'workspace.unsavedChanges': '未保存的更改',
      'workspace.confirmDiscardChanges': '要放弃这些更改吗？',
      'workspace.confirmSignOutDiscard': '退出并放弃所有未保存的更改吗？',
      'drawer.workspace': '工作区',
      'drawer.navigation': '导航',
      'workspace.settings': '工作区设置',
      'workspace.dockSettings': '程序坞设置',
      'drawer.account': '账户',
      'drawer.application': '应用',
      'workspace.domain': '切换域',
      'drawer.notifications': '通知',
      'workspace.noNotifications': '暂无通知',
      'workspace.signOut': '退出登录',
      'workspace.discard': '放弃',
      'workspace.noActions': '没有可用操作',
    },
  }),
  MessagePack.fromJson({
    'locale': 'th',
    'messages': {
      'field.required': 'จำเป็นต้องระบุ',
      'field.error': 'ข้อผิดพลาด',
      'field.retry': 'ลองอีกครั้ง',
      'field.choose': 'เลือก{field}',
      'field.loadFailed': 'โหลด{field}ไม่สำเร็จ',
      'field.loading': 'กำลังโหลด{field}…',
      'validation.choose': 'เลือก{field}',
      'type.apply': 'ใช้ชนิดนี้',
      'type.pending': 'รอดำเนินการ',
      'layout.resizePanels': 'ปรับขนาด{first}และ{second}',
      'collection.list': 'รายการ',
      'collection.grid': 'ตารางกริด',
      'collection.table': 'ตาราง',
      'collection.carousel': 'รายการแนวนอน',
      'collection.previousItems': 'รายการก่อนหน้า',
      'collection.nextItems': 'รายการถัดไป',
      'collection.changeView': 'เปลี่ยนมุมมอง',
      'collection.autoView': 'อัตโนมัติ',
      'collection.search': 'ค้นหา',
      'collection.allFields': 'ทุกฟิลด์',
      'collection.filter': 'กรอง',
      'collection.clearFilter': 'ล้างตัวกรอง',
      'collection.sort': 'เรียงลำดับ',
      'collection.defaultOrder': 'ลำดับเริ่มต้น',
      'collection.ascending': 'จากน้อยไปมาก',
      'collection.descending': 'จากมากไปน้อย',
      'collection.noMatches': 'ไม่พบรายการที่ตรงกัน',
      'command.save': 'บันทึก',
      'command.cancel': 'ยกเลิก',
      'command.delete': 'ลบ',
      'command.close': 'ปิด',
      'command.ok': 'ตกลง',
      'selector.noMatch': 'ไม่พบรายการที่ตรงกัน',
      'selector.searching': 'กำลังค้นหา…',
      'selector.selectOne': 'เลือกหนึ่งรายการ',
      'selector.selected': 'เลือกแล้ว {count} รายการ',
      'validation.enterName': 'ป้อนชื่อ',
      'validation.enterField': 'ป้อน{field}',
      'validation.enterValidJson': 'ป้อน JSON ที่ถูกต้อง',
      'validation.enterPositiveIds': 'ป้อนอาร์เรย์ของ ID ที่เป็นจำนวนบวก',
      'validation.enterJsonObject': 'ป้อนออบเจ็กต์ JSON',
      'validation.enterInt64': 'ป้อนจำนวนเต็มแบบมีเครื่องหมาย 64 บิต',
      'validation.enterDecimal': 'ป้อนเลขทศนิยม',
      'validation.enterWholeNumber': 'ป้อนจำนวนเต็ม',
      'validation.chooseType': 'เลือกชนิด',
      'validation.chooseTarget': 'เลือกเป้าหมาย',
      'validation.chooseValidType': 'เลือกชนิดที่ถูกต้อง',
      'option.targetKind.system': 'ระบบ',
      'option.targetKind.table': 'ตาราง',
      'option.targetKind.model': 'โมเดล',
      'source.loadFailed': 'โหลดระเบียนที่เกี่ยวข้องไม่สำเร็จ',
      'source.retry': 'ลองอีกครั้ง',
      'source.noRecords': 'ไม่มีระเบียนที่เกี่ยวข้อง',
      'source.mayBeTruncated': 'ผลลัพธ์อาจไม่ครบถ้วน',
      'password.title': 'เปลี่ยนรหัสผ่าน',
      'password.currentLabel': 'รหัสผ่านปัจจุบัน',
      'password.newLabel': 'รหัสผ่านใหม่',
      'password.confirmLabel': 'ยืนยันรหัสผ่านใหม่',
      'password.errorEnterCurrent': 'ป้อนรหัสผ่านปัจจุบัน',
      'password.errorLength': 'ใช้อย่างน้อย 8 อักขระ และไม่เกิน 72 ไบต์ UTF-8',
      'password.errorMismatch': 'รหัสผ่านไม่ตรงกัน',
      'password.errorFailed': 'เปลี่ยนรหัสผ่านไม่สำเร็จ',
      'password.saving': 'กำลังบันทึก…',
      'password.change': 'เปลี่ยนรหัสผ่าน',
      'workspace.unsavedChanges': 'มีการเปลี่ยนแปลงที่ยังไม่ได้บันทึก',
      'workspace.confirmDiscardChanges': 'ละทิ้งการเปลี่ยนแปลงหรือไม่',
      'workspace.confirmSignOutDiscard':
          'ออกจากระบบและละทิ้งการเปลี่ยนแปลงที่ยังไม่ได้บันทึกทั้งหมดหรือไม่',
      'drawer.workspace': 'พื้นที่ทำงาน',
      'drawer.navigation': 'การนำทาง',
      'workspace.settings': 'การตั้งค่าพื้นที่ทำงาน',
      'workspace.dockSettings': 'การตั้งค่า Dock',
      'drawer.account': 'บัญชี',
      'drawer.application': 'แอปพลิเคชัน',
      'workspace.domain': 'เปลี่ยนโดเมน',
      'drawer.notifications': 'การแจ้งเตือน',
      'workspace.noNotifications': 'ไม่มีการแจ้งเตือน',
      'workspace.signOut': 'ออกจากระบบ',
      'workspace.discard': 'ละทิ้ง',
      'workspace.noActions': 'ไม่มีการดำเนินการที่ใช้ได้',
    },
  }),
]);

/// Formatting belongs to the window. String identifiers and raw input stay literal.
class JuxFormatter {
  const JuxFormatter();
  String argument(Object value, String tag) {
    final locale = Intl.canonicalizedLocale(tag);
    try {
      if (value is num) {
        return NumberFormat.decimalPattern(locale).format(value);
      }
      if (value is DateTime) return DateFormat.yMd(locale).format(value);
    } on Exception {
      if (tag != 'en') return argument(value, 'en');
      if (value is DateTime) return value.toIso8601String();
    }
    return value.toString();
  }

  String matches(int count, String tag) {
    final n = argument(count, tag);
    // Burmese, Chinese and Thai have a single plural category, so `other`
    // always applies. Omitting `one` would make intl throw for these locales.
    return switch (tag.split('-').first) {
      'my' => '$n ကိုက်ညီမှု',
      'zh' => '$n 个匹配',
      'th' => '$n รายการที่ตรงกัน',
      _ => Intl.plural(
        count,
        locale: 'en',
        one: '$n match',
        other: '$n matches',
      ),
    };
  }
}
