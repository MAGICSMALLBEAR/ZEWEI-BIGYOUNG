import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/ai_assistant.dart';

void main() {
  test('Gemini 模型名稱：空白用預設、去掉 models/ 前綴', () {
    expect(AiAssistantEngine.normalizeModel(null), AiAssistantEngine.defaultModel);
    expect(AiAssistantEngine.normalizeModel('  '), AiAssistantEngine.defaultModel);
    expect(AiAssistantEngine.normalizeModel('models/gemini-2.5-flash'), 'gemini-2.5-flash');
    expect(AiAssistantEngine.normalizeModel(' gemini-2.5-pro '), 'gemini-2.5-pro');
    expect(AiAssistantEngine.defaultModel, isNot(contains('1.5')));
  });

  test('Gemini 錯誤回應取出 message，非 JSON 回原文', () {
    expect(
        AiAssistantEngine.extractApiError(
            '{"error":{"code":404,"message":"models/gemini-1.5-flash is not found","status":"NOT_FOUND"}}'),
        'models/gemini-1.5-flash is not found');
    expect(AiAssistantEngine.extractApiError('<html>502</html>'), '<html>502</html>');
  });
}
