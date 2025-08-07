const BaiduCorrector = require('./src/baidu-corrector');
require('dotenv').config();

// 测试百度纠错功能
async function testBaiduCorrector() {
  const corrector = new BaiduCorrector();
  
  console.log('=== 百度文本纠错测试 ===');
  console.log('百度API配置状态:', corrector.isConfigured() ? '已配置' : '未配置');
  
  if (!corrector.isConfigured()) {
    console.log('请先在 .env 文件中配置百度API密钥');
    console.log('配置步骤:');
    console.log('1. 访问 https://ai.baidu.com/ 创建账号');
    console.log('2. 进入控制台创建自然语言处理应用');
    console.log('3. 获取 App ID, API Key, Secret Key');
    console.log('4. 在 backend/.env 文件中填入对应的值');
    return;
  }

  const testTexts = [
    '我今天以经吃过饭了',
    '这个时侯我们应该出发了',
    '他因该会很高兴',
    '我们再次见面了，真到很开心',
    '做为一个学生，我必需好好学习',
    '他很非常喜欢这个礼物'
  ];

  for (const text of testTexts) {
    console.log(`\n测试文本: "${text}"`);
    try {
      const corrections = await corrector.correctText(text);
      
      if (corrections.length > 0) {
        console.log(`发现 ${corrections.length} 处问题:`);
        corrections.forEach((correction, index) => {
          console.log(`${index + 1}. [${correction.type}] ${correction.original} → ${correction.suggestion}`);
          console.log(`   解释: ${correction.explanation}`);
        });
      } else {
        console.log('未发现问题');
      }
    } catch (error) {
      console.error('纠错失败:', error.message);
    }
  }
}

// 运行测试
if (require.main === module) {
  testBaiduCorrector();
}

module.exports = testBaiduCorrector;