import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/models.dart';

/// 五大防御系统彩色插画（assets/system/{enum}.svg）。未覆盖时变暗。
class SystemArt extends StatelessWidget {
  final DefenseSystem system;
  final double size;
  final bool dim;
  const SystemArt(this.system, {super.key, this.size = 26, this.dim = false});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? 0.26 : 1,
        child: SvgPicture.asset('assets/system/${system.name}.svg',
            width: size, height: size, fit: BoxFit.contain),
      );
}

/// 食物图标：扁平填色 + 黑色描边手绘风格（#232323，64×64）。
/// 按食物名归类，覆盖全部 202 种食物。
class FoodArt extends StatelessWidget {
  final String name;
  final double size;
  final String? iconKey; // 指定图标键（库外食材经 AI 匹配后使用）
  const FoodArt({super.key, required this.name, this.size = 44, this.iconKey});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
        _food[iconKey] ?? _food[_key(name)] ?? _food['leafy']!,
        width: size, height: size, fit: BoxFit.contain,
      );
}

/// 关键词/大类能匹配到图标则返回该键，否则 null（几乎覆盖全部常见食物，避免联网）。
String? foodIconKeyOrNull(String n) => _keyOrNull(n) ?? _guessKey(n);

/// 所有可用的图标键（供 AI 从中挑选最接近的一个）。
List<String> get foodIconKeys => _food.keys.toList();

/// 食物名 → 图标键：先精确关键词，再宽泛大类，最后回退 leafy。
String _key(String n) => _keyOrNull(n) ?? _guessKey(n) ?? 'leafy';

/// 宽泛大类猜测：精确关键词没命中时，按大类给一个同风格图标。无把握返回 null。
String? _guessKey(String n) {
  bool has(String k) => n.contains(k);
  // 海鲜 / 水产
  if (has('龙虾')) return 'lobster';
  if (has('虾')) return 'shrimp';
  if (has('鱿') || has('章鱼') || has('墨鱼') || has('乌贼')) return 'squid';
  if (has('蟹') || has('贝') || has('蛤') || has('蚌') || has('螺') || has('蚝') ||
      has('牡蛎') || has('扇贝') || has('蛏') || has('鲍') || has('海参') || has('海鲜')) return 'oyster';
  if (has('鱼') || has('鳕') || has('鲳') || has('鳗') || has('鲅') || has('鲟') ||
      has('鲭') || has('鲱') || has('鲨') || has('鳝') || has('鳜')) return 'fish';
  // 肉 / 奶
  if (has('培根') || has('腊肉') || has('香肠') || has('火腿') || has('腊肠')) return 'bacon';
  if (has('肉') || has('牛') || has('猪') || has('羊') || has('鸭') || has('鹅') ||
      has('鸡') || has('排') || has('里脊') || has('禽')) return 'poultry';
  if (has('奶酪') || has('芝士') || has('干酪')) return 'cheese';
  if (has('牛奶') || has('酸奶') || has('奶') || has('乳')) return 'milk';
  // 菌菇
  if (has('菇') || has('菌') || has('木耳') || has('银耳') || has('松茸') || has('平菇') || has('金针')) return 'mushroom';
  // 十字花科
  if (has('西兰') || has('西蓝') || has('花菜') || has('花椰') || has('椰菜') ||
      has('球花') || has('芥蓝') || has('宝塔')) return 'broccoli';
  // 瓜类
  if (has('西瓜')) return 'watermelon';
  if (has('哈密') || has('甜瓜') || has('香瓜') || has('蜜瓜') || has('木瓜') || has('南瓜')) return 'melon';
  if (has('瓜') || has('葫芦')) return 'cucumber';
  // 水果
  if (has('草莓')) return 'strawberry';
  if (has('莓') || has('蔓越') || has('黑加仑') || has('醋栗')) return 'berry';
  if (has('樱桃') || has('车厘')) return 'cherry';
  if (has('葡萄') || has('提子')) return 'grape';
  if (has('橙') || has('橘') || has('柑') || has('柚') || has('柠檬') || has('金桔') || has('金橘')) return 'citrus';
  if (has('芒') || has('杧') || has('番石榴') || has('荔枝') || has('龙眼') || has('桂圆') ||
      has('山竹') || has('榴莲') || has('百香') || has('火龙') || has('椰')) return 'mango';
  if (has('猕猴桃') || has('奇异')) return 'kiwi';
  if (has('桃') || has('李') || has('杏') || has('梅') || has('枇杷')) return 'peach';
  if (has('番茄') || has('西红柿') || has('圣女')) return 'tomato';
  if (has('石榴') || has('苹果') || has('梨') || has('果')) return 'apple';
  // 蔬菜 / 根茎 / 调味
  if (has('胡萝卜') || has('萝卜')) return 'carrot';
  if (has('茄')) return 'eggplant';
  if (has('薯') || has('土豆') || has('山药') || has('芋')) return 'potato';
  if (has('洋葱') || has('葱') || has('韭')) return 'onion';
  if (has('蒜')) return 'garlic';
  if (has('椒') || has('辣')) return 'pepper';
  if (has('橄榄')) return 'olive';
  if (has('香料') || has('薄荷') || has('罗勒') || has('迷迭') || has('百里') ||
      has('姜黄') || has('肉桂') || has('香菜') || has('芹') || has('姜')) return 'herb';
  // 豆 / 坚果 / 谷物
  if (has('豆') || has('腐') || has('纳豆')) return 'beans';
  if (has('坚果') || has('仁') || has('核桃') || has('杏仁') || has('腰果') || has('花生') ||
      has('芝麻') || has('栗') || has('松子') || has('瓜子') || has('籽') || has('榛')) return 'nut';
  if (has('米') || has('饭') || has('面') || has('粉') || has('馒头') || has('包') || has('粥') ||
      has('麦') || has('藜') || has('糙') || has('吐司') || has('饼') || has('谷') || has('糕')) return 'bread';
  // 饮品
  if (has('茶')) return 'tea';
  if (has('咖啡')) return 'coffee';
  if (has('红酒') || has('葡萄酒') || has('米酒') || has('黄酒')) return 'wine';
  if (has('啤酒')) return 'beer';
  if (has('汁')) return 'juice';
  if (has('巧克力')) return 'chocolate';
  // 绿叶大类（最后兜底）
  if (has('菜') || has('叶') || has('苗') || has('芽') || has('苋') || has('茼蒿') || has('菠') ||
      has('甘蓝') || has('包菜') || has('卷心') || has('生菜') || has('油麦') || has('芥') || has('葵')) return 'leafy';
  return null;
}

/// 食物名 → 图标键。顺序很重要：更具体/更易误伤的关键词排在前面。无匹配返回 null。
String? _keyOrNull(String n) {
  bool has(String k) => n.contains(k);
  if (has('墨鱼')) return 'squid';
  if (has('汁')) return 'juice';
  if (has('葡萄酒') || has('红酒')) return 'wine';
  if (has('啤酒')) return 'beer';
  if (has('咖啡')) return 'coffee';
  if (has('茶')) return 'tea';
  if (has('巧克力')) return 'chocolate';
  if (has('奶酪') || has('干酪')) return 'cheese';
  if (has('酸奶')) return 'milk';
  if (has('火腿')) return 'bacon';
  if (has('鸡')) return 'poultry';
  if (has('泡菜') || has('酸菜')) return 'leafy';
  if (has('松露') || has('舞茸') || has('菇') || has('菌')) return 'mushroom';
  if (has('芝麻菜')) return 'leafy';
  if (has('杏仁') || has('核桃') || has('腰果') || has('栗子') || has('松子') ||
      has('开心果') || has('碧根果') || has('夏威夷果') || has('坚果') || has('榛子') ||
      has('花生') || has('芝麻') || has('葵花子') || has('南瓜子') || has('西葫芦籽') ||
      has('奇亚籽') || has('亚麻籽') || has('巴西')) return 'nut';
  if (has('米糠') || has('大麦') || has('谷物') || has('面包')) return 'bread';
  if (has('豆')) return 'beans';
  if (has('番茄') || has('圣女果')) return 'tomato';
  if (has('西瓜')) return 'watermelon';
  if (has('木瓜')) return 'melon';
  if (has('柚') || has('橙') || has('柿')) return 'citrus';
  if (has('葡萄')) return 'grape';
  if (has('草莓')) return 'strawberry';
  if (has('莓') || has('覆盆子') || has('枸杞') || has('卡姆果') || has('腺肋')) return 'berry';
  if (has('樱桃')) return 'cherry';
  if (has('苹果') || has('石榴')) return 'apple';
  if (has('油桃') || has('桃') || has('李') || has('杏')) return 'peach';
  if (has('芒果') || has('杧果') || has('番石榴') || has('荔枝')) return 'mango';
  if (has('奇异果')) return 'kiwi';
  if (has('胡萝卜')) return 'carrot';
  if (has('茄子')) return 'eggplant';
  if (has('土豆')) return 'potato';
  if (has('洋葱')) return 'onion';
  if (has('蒜')) return 'garlic';
  if (has('辣椒')) return 'pepper';
  if (has('西蓝花') || has('西兰花') || has('花椰') || has('球花') || has('芥蓝')) return 'broccoli';
  if (has('苦瓜') || has('西葫芦') || has('瓜')) return 'cucumber';
  if (has('肉桂') || has('薄荷') || has('牛至') || has('迷迭香') || has('百里香') ||
      has('罗勒') || has('鼠尾草') || has('马郁兰') || has('姜黄') || has('藏红花') ||
      has('甘草') || has('刺山柑') || has('人参') || has('山葵')) return 'herb';
  if (has('橄榄')) return 'olive';
  if (has('蚝油') || has('牡蛎') || has('蛤') || has('蛏') || has('海参')) return 'oyster';
  if (has('龙虾')) return 'lobster';
  if (has('虾')) return 'shrimp';
  if (has('鱼') || has('鲑') || has('鲂') || has('鲈') || has('鲷')) return 'fish';
  return null;
}

String _svg(String inner) =>
    '<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">'
    '<g fill="none" stroke="#232323" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">'
    '$inner</g></svg>';

final Map<String, String> _food = {
  'fish': _svg(
      '<path d="M8 32c8-12 26-12 34 0-8 12-26 12-34 0z" fill="#F2956E"/>'
      '<path d="M42 32 56 23v18z" fill="#F2956E"/>'
      '<path d="M12 35c7 5.5 21 5.5 28 0" stroke="#F9C2A9" stroke-width="3"/>'
      '<path d="M20 21c4-3 9-3 13 0" stroke-width="2.2"/>'
      '<path d="M22 25c-2 4-2 9 0 13"/>'
      '<circle cx="16" cy="30" r="2" fill="#232323" stroke="none"/>'),
  'berry': _svg(
      '<path d="M41 19c8-5 15-3 15-3s-1 9-10 10z" fill="#8FB76A"/>'
      '<circle cx="24" cy="31" r="11" fill="#6E7CC0"/>'
      '<circle cx="43" cy="30" r="10" fill="#6E7CC0"/>'
      '<circle cx="32" cy="42" r="12" fill="#7C8AD0"/>'
      '<circle cx="27" cy="37" r="3.4" fill="#AAB4E8" stroke="none"/>'
      '<path d="M32 37v6M28 39l8 4M36 39l-8 4" stroke-width="2"/>'),
  'tea': _svg(
      '<ellipse cx="32" cy="52" rx="20" ry="4" fill="#EDE6D6"/>'
      '<path d="M16 30h32l-3 16a6 6 0 0 1-6 5H25a6 6 0 0 1-6-5z" fill="#FBF7EE"/>'
      '<ellipse cx="32" cy="31" rx="16" ry="4.5" fill="#A7C957"/>'
      '<path d="M30 30c-1-6 3-9 8-9 0 6-3 9-8 9z" fill="#7FB04E"/>'
      '<path d="M26 22c3-3 3-6 0-9M37 22c3-3 3-6 0-9" stroke="#9AA0A6" stroke-width="2.2"/>'),
  'broccoli': _svg(
      '<path d="M18 31a8 8 0 0 1-3-14 8 8 0 0 1 10-8 9 9 0 0 1 18 0 8 8 0 0 1 10 8 8 8 0 0 1-3 14z" fill="#6FA94B"/>'
      '<circle cx="24" cy="18" r="3" fill="#8FC468" stroke="none"/>'
      '<circle cx="34" cy="15" r="2.4" fill="#8FC468" stroke="none"/>'
      '<path d="M26 31v13a6 6 0 0 0 12 0V31z" fill="#CDE0A6"/>'),
  'apple': _svg(
      '<path d="M32 21c-4-4-12-3-15 3-3 6-1 17 4 22 3 3 5 2 7 2h8c2 0 4 1 7-2 5-5 7-16 4-22-3-6-11-7-15-3z" fill="#E2574C"/>'
      '<path d="M32 21v-7"/>'
      '<path d="M33 16c2-4 7-5 11-4-1 4-5 6-9 5z" fill="#7FB04E"/>'
      '<path d="M24 29c-2 3-2 7 0 11" stroke="#F2A39C"/>'),
  'peach': _svg(
      '<path d="M32 23c-9-2-17 4-17 13 0 9 7 16 17 16s17-7 17-16c0-9-8-15-17-13z" fill="#F4A86E"/>'
      '<path d="M32 23v29" stroke="#E0865A" stroke-width="2"/>'
      '<path d="M32 23c1-4 5-7 10-6-1 5-5 7-10 6z" fill="#7FB04E"/>'),
  'cherry': _svg(
      '<circle cx="22" cy="44" r="9" fill="#D84A54"/>'
      '<circle cx="42" cy="46" r="8" fill="#D84A54"/>'
      '<path d="M22 35C24 22 36 16 44 16"/>'
      '<path d="M42 38C40 28 44 20 44 16"/>'
      '<path d="M44 16c3-3 8-3 11-1-2 4-7 5-11 3z" fill="#7FB04E"/>'
      '<circle cx="19" cy="41" r="2" fill="#F0959B" stroke="none"/>'),
  'grape': _svg(
      '<path d="M32 16v-4"/>'
      '<path d="M33 13c2-3 6-4 10-2-1 3-5 5-9 4z" fill="#7FB04E"/>'
      '<circle cx="32" cy="22" r="6" fill="#8E6CB8"/>'
      '<circle cx="24" cy="30" r="6" fill="#8E6CB8"/>'
      '<circle cx="40" cy="30" r="6" fill="#8E6CB8"/>'
      '<circle cx="32" cy="36" r="6" fill="#7E5AA6"/>'
      '<circle cx="23" cy="42" r="6" fill="#7E5AA6"/>'
      '<circle cx="41" cy="42" r="6" fill="#7E5AA6"/>'
      '<circle cx="32" cy="48" r="6" fill="#7E5AA6"/>'),
  'watermelon': _svg(
      '<path d="M10 20h44L32 52z" fill="#E66B7A"/>'
      '<path d="M12 22h40" stroke="#6FA94B" stroke-width="5"/>'
      '<circle cx="26" cy="29" r="1.6" fill="#232323" stroke="none"/>'
      '<circle cx="36" cy="31" r="1.6" fill="#232323" stroke="none"/>'
      '<circle cx="31" cy="39" r="1.6" fill="#232323" stroke="none"/>'),
  'citrus': _svg(
      '<circle cx="32" cy="35" r="17" fill="#F2A23A"/>'
      '<path d="M30 18c1-4 5-6 9-5-1 4-4 6-8 6z" fill="#7FB04E"/>'
      '<path d="M26 30c4-3 8-3 12 0" stroke="#F8C580"/>'),
  'strawberry': _svg(
      '<path d="M32 24c-10 0-16 6-16 14 0 8 8 18 16 18s16-10 16-18c0-8-6-14-16-14z" fill="#E2574C"/>'
      '<path d="M32 16c4-4 10-4 14-2-1 5-5 7-10 7M32 16c-4-4-10-4-14-2 1 5 5 7 10 7" fill="#7FB04E"/>'
      '<circle cx="26" cy="34" r="1.4" fill="#FBD38D" stroke="none"/>'
      '<circle cx="34" cy="33" r="1.4" fill="#FBD38D" stroke="none"/>'
      '<circle cx="30" cy="40" r="1.4" fill="#FBD38D" stroke="none"/>'
      '<circle cx="38" cy="40" r="1.4" fill="#FBD38D" stroke="none"/>'
      '<circle cx="32" cy="47" r="1.4" fill="#FBD38D" stroke="none"/>'),
  'kiwi': _svg(
      '<circle cx="32" cy="34" r="18" fill="#9E7B53"/>'
      '<circle cx="32" cy="34" r="13" fill="#A7C957"/>'
      '<circle cx="32" cy="34" r="4" fill="#EDE6D6" stroke="none"/>'
      '<circle cx="32" cy="22" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="32" cy="46" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="20" cy="34" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="44" cy="34" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="24" cy="26" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="40" cy="26" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="24" cy="42" r="1.2" fill="#232323" stroke="none"/>'
      '<circle cx="40" cy="42" r="1.2" fill="#232323" stroke="none"/>'),
  'mango': _svg(
      '<path d="M40 16c10 2 14 12 10 22-4 9-14 14-24 12-7-1-12-7-10-15 3-13 14-21 24-19z" fill="#F2B23A"/>'
      '<path d="M38 24c-6 2-11 8-13 16" stroke="#F8D27A"/>'
      '<path d="M40 16c3-3 7-3 10-1-2 4-6 5-9 3z" fill="#7FB04E"/>'),
  'tomato': _svg(
      '<circle cx="32" cy="36" r="17" fill="#E2574C"/>'
      '<path d="M32 22v-5M32 22l-6-3M32 22l6-3M32 22l-7 1M32 22l7 1" stroke="#6FA94B"/>'
      '<path d="M24 30c-2 4-2 8 0 11" stroke="#F2A39C"/>'),
  'melon': _svg(
      '<path d="M12 40a26 26 0 0 1 40 0z" fill="#F2C66E"/>'
      '<path d="M14 40h36" stroke="#9DB86A" stroke-width="4"/>'
      '<path d="M22 36c0-2 1-4 3-6M32 34v-4M42 36c0-2-1-4-3-6" stroke="#E0A85A" stroke-width="2"/>'),
  'carrot': _svg(
      '<path d="M26 24C24 24 24 26 25 28L29 50c.6 2.4 4 2.4 4.6 0L37 28c.6-2 0-4-2-4z" fill="#EE8A3C"/>'
      '<path d="M28 26V17M32 24l5-7M30 25l-5-6" stroke="#6FA94B"/>'
      '<path d="M27 33l6 1.6M27 40l5 1.4" stroke="#C96E2A" stroke-width="2"/>'),
  'eggplant': _svg(
      '<path d="M44 18c4 1 5 5 3 10-4 9-13 18-23 18-6 0-10-5-8-11 3-11 18-20 28-17z" fill="#7A5AA0"/>'
      '<path d="M44 18c1-3 4-5 7-4-1 3-3 5-6 5M43 20l4-4" stroke="#6FA94B" stroke-width="2.2"/>'
      '<path d="M24 32c2-3 5-5 8-6" stroke="#A98FCB"/>'),
  'potato': _svg(
      '<ellipse cx="32" cy="34" rx="20" ry="14" fill="#C99A6B"/>'
      '<circle cx="24" cy="30" r="1.6" fill="#A8784E" stroke="none"/>'
      '<circle cx="38" cy="32" r="1.6" fill="#A8784E" stroke="none"/>'
      '<circle cx="30" cy="39" r="1.4" fill="#A8784E" stroke="none"/>'),
  'onion': _svg(
      '<path d="M32 18c8 6 14 14 14 22 0 8-6 14-14 14s-14-6-14-14c0-8 6-16 14-22z" fill="#E6C36A"/>'
      '<path d="M32 18v36M24 26c-2 6-2 16 0 24M40 26c2 6 2 16 0 24" stroke="#C99A3C" stroke-width="2"/>'
      '<path d="M32 18l-3-6M32 18l3-6" stroke="#8FB76A" stroke-width="2.2"/>'),
  'garlic': _svg(
      '<path d="M32 16c7 6 12 16 12 24 0 9-5 14-12 14s-12-5-12-14c0-8 5-18 12-24z" fill="#F3EFE6"/>'
      '<path d="M32 18v34M26 28c-2 6-2 16 0 23M38 28c2 6 2 16 0 23" stroke="#D8D0C0" stroke-width="2"/>'
      '<path d="M32 16c0-3 2-5 4-6M32 16c0-3-2-5-4-6" stroke="#CFC7B5" stroke-width="2.2"/>'),
  'pepper': _svg(
      '<path d="M44 18c-1 4-4 6-8 7-10 2-18 9-18 18 0 5 4 8 9 7 12-2 21-13 21-25 0-3-1-6-4-7z" fill="#E2574C"/>'
      '<path d="M44 18c0-3 2-5 5-5l4 1" stroke="#6FA94B" stroke-width="2.6"/>'
      '<path d="M24 42c2-4 6-7 10-8" stroke="#F0A39C" stroke-width="2.2"/>'),
  'cucumber': _svg(
      '<rect x="14" y="26" width="36" height="14" rx="7" fill="#7FB04E"/>'
      '<path d="M22 30v6M30 29v8M38 30v6M44 31v4" stroke="#5C8C3A" stroke-width="2"/>'),
  'leafy': _svg(
      '<path d="M32 14C18 14 12 26 12 36c0 12 9 18 20 18s20-6 20-18c0-10-6-22-20-22z" fill="#7FB04E"/>'
      '<path d="M32 18c-6 6-9 14-9 24M32 18c6 6 9 14 9 24M22 26c-3 4-4 8-4 13M42 26c3 4 4 8 4 13" stroke="#5C8C3A" stroke-width="2"/>'),
  'mushroom': _svg(
      '<path d="M12 34a20 20 0 0 1 40 0z" fill="#C0705A"/>'
      '<path d="M26 34v9a6 6 0 0 0 12 0v-9z" fill="#EDE6D6"/>'
      '<circle cx="24" cy="26" r="2.5" fill="#E0A89A" stroke="none"/>'
      '<circle cx="38" cy="24" r="2" fill="#E0A89A" stroke="none"/>'),
  'nut': _svg(
      '<path d="M32 12c7 0 11 6 9 12-1 4-1 6 0 10 2 6-2 14-9 14s-11-8-9-14c1-4 1-6 0-10-2-6 2-12 9-12z" fill="#C99A6B"/>'
      '<path d="M24 26c5 3 11 3 16 0M24 40c5 3 11 3 16 0" stroke="#A8784E" stroke-width="2"/>'),
  'beans': _svg(
      '<path d="M16 40c-2-12 10-24 22-22 6 1 9 6 8 10-8-2-18 4-20 14-1 5-9 3-10-2z" fill="#8FB76A"/>'
      '<circle cx="26" cy="34" r="3" fill="#A7C957" stroke-width="1.8"/>'
      '<circle cx="33" cy="30" r="3" fill="#A7C957" stroke-width="1.8"/>'
      '<circle cx="40" cy="28" r="3" fill="#A7C957" stroke-width="1.8"/>'),
  'bread': _svg(
      '<path d="M12 38c0-8 6-14 20-14s20 6 20 14c0 3-2 5-5 5H17c-3 0-5-2-5-5z" fill="#D8A86A"/>'
      '<path d="M22 30c1 3 1 6 0 9M32 29c1 3 1 7 0 10M42 30c1 3 1 6 0 9" stroke="#B07C3C" stroke-width="2"/>'),
  'cheese': _svg(
      '<path d="M12 42 44 24l8 6v12H12z" fill="#F2C84B"/>'
      '<circle cx="22" cy="36" r="2.4" fill="#E0A82E" stroke="none"/>'
      '<circle cx="33" cy="34" r="2" fill="#E0A82E" stroke="none"/>'
      '<circle cx="28" cy="40" r="1.6" fill="#E0A82E" stroke="none"/>'),
  'milk': _svg(
      '<path d="M20 16h24l-3 34a4 4 0 0 1-4 4H27a4 4 0 0 1-4-4z" fill="#FBF7EE"/>'
      '<path d="M21 24h22" stroke="#D8E4EC" stroke-width="6"/>'
      '<path d="M20 16h24" stroke-width="2.4"/>'),
  'herb': _svg(
      '<path d="M32 52V20" stroke="#5C8C3A" stroke-width="2.6"/>'
      '<path d="M32 26c5-4 10-3 13-1-1 5-6 8-13 5zM32 26c-5-4-10-3-13-1 1 5 6 8 13 5z" fill="#7FB04E"/>'
      '<path d="M32 38c4-3 9-3 11-1-1 4-5 6-11 4zM32 38c-4-3-9-3-11-1 1 4 5 6 11 4z" fill="#7FB04E"/>'),
  'olive': _svg(
      '<ellipse cx="28" cy="37" rx="9" ry="12" fill="#8FA63C"/>'
      '<ellipse cx="42" cy="33" rx="8" ry="11" fill="#6F8C2C"/>'
      '<path d="M30 25c2-5 8-8 14-7" stroke="#6FA94B" stroke-width="2.4"/>'
      '<path d="M44 18l4-3" stroke="#6FA94B" stroke-width="2.2"/>'),
  'shrimp': _svg(
      '<path d="M46 22c-12-2-24 6-24 18 0 7 5 11 11 11 5 0 9-3 11-7" stroke="#F2956E" stroke-width="7"/>'
      '<path d="M46 22c2-3 6-3 9-1M46 22c0-3 2-6 5-7" stroke-width="2.2"/>'
      '<circle cx="34" cy="44" r="2" fill="#232323" stroke="none"/>'),
  'lobster': _svg(
      '<path d="M32 20c-4 0-7 3-7 7l1 18c0 6 3 9 6 9s6-3 6-9l1-18c0-4-3-7-7-7z" fill="#E2574C"/>'
      '<path d="M25 26c-6-2-10 2-12 6M39 26c6-2 10 2 12 6" stroke="#E2574C" stroke-width="5"/>'
      '<path d="M28 18l-3-6M36 18l3-6" stroke-width="2.2"/>'
      '<path d="M27 48l-6 5M37 48l6 5" stroke="#E2574C" stroke-width="3.5"/>'),
  'oyster': _svg(
      '<path d="M12 38c0-12 9-22 20-22s20 10 20 22z" fill="#E0CBA8"/>'
      '<path d="M12 38h40"/>'
      '<path d="M32 16v22M22 20l4 18M42 20l-4 18" stroke="#C9B48A" stroke-width="2"/>'
      '<circle cx="32" cy="42" r="4" fill="#F3E0C8"/>'),
  'squid': _svg(
      '<path d="M32 14c8 0 13 7 13 16 0 6-2 10-2 14 0 4-3 6-5 3l-2-3-2 3c-1 2-3 2-4 0l-2-3-2 3c-2 3-5 1-5-3 0-4-2-8-2-14 0-9 5-16 13-16z" fill="#C99AD0"/>'
      '<circle cx="27" cy="26" r="2" fill="#232323" stroke="none"/>'
      '<circle cx="37" cy="26" r="2" fill="#232323" stroke="none"/>'),
  'poultry': _svg(
      '<path d="M40 16c8 0 12 6 11 13-1 6-6 9-11 9-3 0-5 2-6 5-2 5-8 7-12 3s-2-10 3-12c3-1 5-3 5-6 0-5 4-12 10-12z" fill="#E0A86A"/>'
      '<path d="M24 44l-7 7M20 40l-6 6" stroke="#F3EFE6" stroke-width="4"/>'),
  'bacon': _svg(
      '<path d="M14 24c8-4 12 4 20 0s12-4 16-2l-4 22c-8-4-12 4-20 0s-12-4-16-2z" fill="#E08C8C"/>'
      '<path d="M16 32c8-4 12 4 20 0s10-3 14-1" stroke="#C96A6A" stroke-width="2.4"/>'),
  'coffee': _svg(
      '<path d="M16 24h26v10a13 13 0 0 1-26 0z" fill="#C08A5A"/>'
      '<ellipse cx="29" cy="24" rx="13" ry="4" fill="#6B4A2E"/>'
      '<path d="M42 27h5a6 6 0 0 1 0 12h-3" stroke-width="2.4"/>'
      '<path d="M24 14c-2 3 2 5 0 8M33 14c-2 3 2 5 0 8" stroke="#9AA0A6" stroke-width="2.2"/>'),
  'beer': _svg(
      '<path d="M18 24h22v26a4 4 0 0 1-4 4H22a4 4 0 0 1-4-4z" fill="#F2B23A"/>'
      '<path d="M40 28h6a5 5 0 0 1 0 12h-3" stroke-width="2.4"/>'
      '<path d="M18 24c0-5 5-8 11-8s11 3 11 8z" fill="#FBF7EE"/>'
      '<path d="M24 34v12M30 34v12M36 34v12" stroke="#D89A2A" stroke-width="2"/>'),
  'wine': _svg(
      '<path d="M20 14h24c0 12-6 20-12 20s-12-8-12-20z" fill="#8E3B52"/>'
      '<path d="M20 14h24"/>'
      '<path d="M32 34v14M22 50h20"/>'),
  'juice': _svg(
      '<path d="M20 22h24l-3 30a3 3 0 0 1-3 3H26a3 3 0 0 1-3-3z" fill="#F2A23A"/>'
      '<path d="M20 22h24"/>'
      '<path d="M38 22 46 10"/>'
      '<path d="M24 30h16" stroke="#F8C580" stroke-width="2.2"/>'),
  'chocolate': _svg(
      '<rect x="18" y="16" width="28" height="32" rx="3" fill="#6B4A2E"/>'
      '<path d="M32 16v32M18 27h28M18 37h28" stroke="#4A3220" stroke-width="2.2"/>'),
};
