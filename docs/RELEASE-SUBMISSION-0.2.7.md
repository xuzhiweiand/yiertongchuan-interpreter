# v0.2.7 应用市场提审记录（AI 生成合成内容标识整改）

- 提交时间：2026-12-21 21:09（UTC+8）
- 应用：译耳同传 · `com.yiertongchuan.interpreter`
- 版本：**0.2.7 / versionCode 1000008**（仅手机）
- AGC App ID：`6917621194027244489`
- 发布包：`build/outputs/default/yiertongchuan-interpreter-default-signed.app`
  - 338,806 bytes，SHA-256 `DAD514355F6202B1BA1DA0D464E05929542BF71985F7277652075E7E557A1F2E`
  - 发布证书（Release）签名；`compatibleSdkVersion=26.0.0`、`deviceTypes=["phone"]`
- AGC packageId：`2110460665574480256`（编译成功）
- AI 声明：`isAiGenerate=1`、`aiTypes=[1,3]`（文本生成 + 音频合成）
- 提审结果：`success`，`releaseState=12`（预审中）

## 本次新增的 AI 生成合成内容显式标识

1. 译文卡片顶部：`AI 生成译文 · 仅供参考`（v0.2.6 已有）
2. 译文正文下方：`以上内容由人工智能生成合成（AI 生成），仅供参考`（v0.2.7 新增）
3. 历史记录每条译文：`AI 生成译文` 标签（v0.2.7 新增）
4. 朗读时：`AI 合成语音朗读中`（v0.2.7 修改）
5. 页面底部常驻：`语音识别与译文由 AI 生成，仅供参考`（v0.2.7 新增）
6. 设置页：`AI 内容标识：译文为 AI 生成文本（机器翻译/大模型），朗读语音为 AI 合成语音（系统 TTS）；本应用不提供生成内容的文件导出或下载。`（v0.2.7 新增）

隐式标识：本应用不提供生成内容的文件导出、下载、另存为文件或对外分享，不涉及文件元数据隐式标识及文件完整覆盖式标识。

## 审核材料（已上传）

材料包：`docs/ai-labeling/ai-labeling-materials-v0.2.7.zip`
（SHA-256 `80433C9A1C90FE813F2A2CF5451F9F2592017DBDF0F787F367964864257192FB`）

- `人工智能生成合成内容标识说明.pdf` — 标识方案说明
- `01-译文显式标识.jpg` — 应用内译文卡片、正文下方、历史记录与底部提示的显式标识截图
- `02-设置页AI标识说明.jpg` — 设置页 AI 内容标识说明截图

材料 ZIP 已上传 AGC 并通过 `PUT /api/publish/v3/app-file-info` 的 `otherCertificatesURL` 字段关联到应用（版权信息 → 授权书及其他材料）。

> 截图来自 API 23 模拟器（临时降低 minSDK 构建，仅用于截图取证）；最终提审包已恢复 `compatibleSdkVersion=26.0.0` 并用 Release 证书重新构建。
