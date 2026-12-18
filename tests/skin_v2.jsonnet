// 检查皮肤 V2 的状态覆盖、布局、样式引用和生成配置。
// 在仓库根目录运行：jsonnet tests/skin_v2.jsonnet
// 测试通过时输出 {"result": "ok"}；失败时显示断言错误。

local basic = import '../jsonnet/Styles/BasicStyle.libsonnet';
local main = import '../jsonnet/main.jsonnet';
local layouts = {
  pinyin9: import '../jsonnet/Components/Pinyin/Pinyin9.libsonnet',
  pinyin14: import '../jsonnet/Components/Pinyin/Pinyin14.libsonnet',
  pinyin17: import '../jsonnet/Components/Pinyin/Pinyin17.libsonnet',
  pinyin18: import '../jsonnet/Components/Pinyin/Pinyin18.libsonnet',
  pinyin26: import '../jsonnet/Components/Pinyin/Pinyin26.libsonnet',
  bopomofo: import '../jsonnet/Components/Pinyin/PinyinBopomofo.libsonnet',
  sigma: import '../jsonnet/Components/Pinyin/PinyinSigma.libsonnet',
  alphabetic: import '../jsonnet/Components/Alphabetic.libsonnet',
  temp26: import '../jsonnet/Components/Pinyin/PinyinTemp26.libsonnet',
  numeric9: import '../jsonnet/Components/Numeric/Numeric9.libsonnet',
  numericRow: import '../jsonnet/Components/Numeric/NumericRow.libsonnet',
  numericRowEn: import '../jsonnet/Components/Numeric/NumericRowEn.libsonnet',
  numericHex: import '../jsonnet/Components/Numeric/NumericHex.libsonnet',
  symbolicRow: import '../jsonnet/Components/Symbolic/SymbolicRow.libsonnet',
  symbolicRowEn: import '../jsonnet/Components/Symbolic/SymbolicRowEn.libsonnet',
  symbolicClassified: import '../jsonnet/Components/Symbolic/SymbolicClassified.libsonnet',
};
local legacyFields = [
  'uppercasedStateAction', 'uppercasedStateForegroundStyle',
  'capsLockedStateForegroundStyle', 'preeditStateAction',
  'notification', 'notificationType', 'conditionKey', 'conditionValue',
];
local referenceFields = [
  'backgroundStyle', 'foregroundStyle', 'swipeUpForegroundStyle', 'swipeDownForegroundStyle',
  'hintStyle', 'hintSymbolsStyle', 'hintSymbolsGridStyle', 'selectedBackgroundStyle', 'animation',
];
local checkNode(node) =
  if std.isArray(node) then
    std.all([checkNode(item) for item in node])
  else if std.isObject(node) then
    std.all([!std.member(legacyFields, key) && checkNode(node[key]) for key in std.objectFields(node)])
  else true;
local checkReferences(node, layout) =
  if std.isArray(node) then
    std.all([checkReferences(item, layout) for item in node])
  else if std.isObject(node) then
    std.all([
      (
        if std.member(referenceFields, key) then
          local names = if std.isArray(node[key]) then node[key] else [node[key]];
          std.all([!std.isString(name) || std.objectHas(layout, name) for name in names])
        else true
      ) && checkReferences(node[key], layout)
      for key in std.objectFields(node)
    ])
  else true;
local checkLayout(layout) =
  assert checkNode(layout) : '生成的布局包含 V1 字段';
  assert std.objectHas(layout, 'keyboardStyle') && std.objectHas(layout, 'toolbarStyle') : '缺少键盘或工具栏样式';
  assert checkReferences(layout, layout) : '生成的布局存在未定义的样式引用';
  true;
local button = basic.newAlphabeticButton('test', false, {
  action: { character: 'a' },
  uppercased: { action: { character: 'A' } },
  swipeUp: { action: { character: '1' } },
  whenPreeditChanged: { action: { character: 'b' }, text: '输入' },
  whenKeyboardAction: [
    { notificationKeyboardAction: 'space', action: 'enter', text: 'first' },
    { notificationKeyboardAction: 'space', action: 'backspace', text: 'second' },
  ],
  whenReturnKeyChanged: [
    { returnKeyType: [1, 7], text: 'first' },
    { returnKeyType: [7], text: 'second' },
  ],
  whenRimeOptionChanged: { optionName: 'ascii_mode', optionValue: true, text: '英' },
  whenRimeSchemaChanged: { rimeSchemaID: 'test_schema', text: '方案' },
});
local b = button.test;
local outputs = main(false);
local lock = layouts.symbolicClassified.new(false, true).lockButton;
local pinyin = std.parseJson(outputs['light/pinyinPortrait.yaml']);
assert std.parseYaml(outputs['config.yaml']).schemaVersion == 2;
assert std.parseYaml(outputs['config.yaml']).pinyin.phone.portrait == 'pinyinPortrait';
assert b.uppercased.action == { character: 'A' };
assert b.uppercased.foregroundStyle == ['testUppercasedForegroundStyle', 'testSwipeUpForegroundStyle'];
assert b.preediting.action == { character: 'b' };
assert b.preediting.foregroundStyle == ['testPreeditChangedForegroundStyle'];
assert b.states[0].action == 'backspace' && b.states[1].action == 'enter';
assert b.states[2].when.returnKeyType == [7] && b.states[3].when.returnKeyType == [1, 7];
assert b.states[4].when == { rimeOption: 'ascii_mode', value: true };
assert b.states[5].when == { rimeSchema: 'test_schema' };
assert std.all([std.objectHas(button, name) for state in b.states for name in state.foregroundStyle]);
assert lock.foregroundStyle == ['unlockButtonForegroundStyle'];
assert lock.states[0].when.symbolicKeyboardLocked && lock.states[0].foregroundStyle == 'lockButtonForegroundStyle';
assert pinyin.spaceButton.action == 'space' && std.objectHas(pinyin.spaceButton, 'preediting');
assert pinyin.toolbarTraditionalButton.states[0].when == { rimeOption: 'traditionalization', value: true };
assert std.all([
  checkLayout(layouts[name].new(isDark, isPortrait))
  for name in std.objectFields(layouts)
  for isDark in [false, true]
  for isPortrait in [false, true]
]);
assert std.all([
  checkLayout(std.parseJson(outputs[name]))
  for name in std.objectFields(outputs)
  if name != 'config.yaml'
]);
{ result: 'ok' }
