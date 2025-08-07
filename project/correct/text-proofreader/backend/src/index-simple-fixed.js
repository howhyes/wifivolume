const express = require('express');
const cors = require('cors');
require('dotenv').config();
const BaiduCorrector = require('./baidu-corrector');

const app = express();
const PORT = process.env.PORT || 3005;
const baiduCorrector = new BaiduCorrector();

// 中间件
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// 内存存储
const documents = [];
let documentIdCounter = 1;

// 健康检查
app.get('/api/health', (req, res) => {
  res.json({ 
    status: 'OK', 
    timestamp: new Date().toISOString(), 
    database: 'memory-storage',
    baiduApi: baiduCorrector.isConfigured() ? 'configured' : 'not-configured'
  });
});

// 校对文本接口
app.post('/api/proofread', async (req, res) => {
  try {
    const { text, title } = req.body;
    
    if (!text || !text.trim()) {
      return res.status(400).json({ error: '文本内容不能为空' });
    }

    let corrections = [];

    // 尝试使用百度API进行智能纠错
    if (baiduCorrector.isConfigured()) {
      try {
        corrections = await baiduCorrector.correctText(text.trim());
        console.log('使用百度AI进行智能纠错');
      } catch (error) {
        console.log('百度API调用失败，使用备用规则匹配:', error.message);
        corrections = proofreadText(text.trim());
      }
    } else {
      // 如果未配置百度API，使用规则匹配
      console.log('未配置百度API，使用规则匹配');
      corrections = proofreadText(text.trim());
    }

    // 保存到内存
    const document = {
      id: String(documentIdCounter++),
      title: title || '未命名文档',
      content: text.trim(),
      originalText: text,
      corrections: corrections,
      createdAt: new Date(),
      updatedAt: new Date()
    };

    documents.push(document);

    res.json({
      success: true,
      documentId: document.id,
      title: document.title,
      corrections: corrections,
      apiSource: baiduCorrector.isConfigured() ? 'baidu-ai' : 'rule-based',
      summary: {
        totalCorrections: corrections.length,
        spelling: corrections.filter(c => c.type === 'spelling').length,
        grammar: corrections.filter(c => c.type === 'grammar').length,
        punctuation: corrections.filter(c => c.type === 'punctuation').length,
        expression: corrections.filter(c => c.type === 'expression').length
      }
    });
  } catch (error) {
    console.error('校对处理错误:', error);
    res.status(500).json({ error: error.message || '校对处理失败' });
  }
});

// 简单的校对引擎实现
function proofreadText(text) {
  const corrections = [];
  
  // 扩展的错别字检测规则
  const rules = [
    // 常见错别字
    { search: '以经', replace: '已经', type: 'spelling', explanation: '常见错别字' },
    { search: '时侯', replace: '时候', type: 'spelling', explanation: '常见错别字' },
    { search: '因该', replace: '应该', type: 'spelling', explanation: '常见错别字' },
    { search: '在次', replace: '再次', type: 'spelling', explanation: '常见错别字' },
    { search: '真到', replace: '真的', type: 'spelling', explanation: '常见错别字' },
    { search: '做为', replace: '作为', type: 'spelling', explanation: '常见错别字' },
    { search: '像是', replace: '像是', type: 'spelling', explanation: '检查是否应为"像"' },
    { search: '不只', replace: '不只', type: 'spelling', explanation: '检查是否应为"不止"' },
    { search: '必需', replace: '必须', type: 'spelling', explanation: '"必需"vs"必须"' },
    { search: '决对', replace: '绝对', type: 'spelling', explanation: '常见错别字' },
    
    // 语法错误
    { search: '很非常', replace: '非常', type: 'grammar', explanation: '程度副词重复' },
    { search: '最最', replace: '最', type: 'grammar', explanation: '副词重复' },
    { search: '完全完全', replace: '完全', type: 'grammar', explanation: '副词重复' },
    
    // 标点符号
    { search: '，。', replace: '。', type: 'punctuation', explanation: '标点符号重复' },
    { search: '。。', replace: '。', type: 'punctuation', explanation: '句号重复' },
    { search: '？？', replace: '？', type: 'punctuation', explanation: '问号重复' },
    { search: '，，', replace: '，', type: 'punctuation', explanation: '逗号重复' },
    { search: '！。', replace: '！', type: 'punctuation', explanation: '感叹号和句号重复' },
    
    // 的地得用法
    { search: '的的地', replace: '的地', type: 'spelling', explanation: '重复使用了"的"' },
    { search: '的地得', replace: '的', type: 'spelling', explanation: '检查"的"的用法是否正确' }
  ];

  for (const rule of rules) {
    let index = 0;
    while ((index = text.indexOf(rule.search, index)) !== -1) {
      corrections.push({
        start: index,
        end: index + rule.search.length,
        type: rule.type,
        original: rule.search,
        suggestion: rule.replace,
        explanation: rule.explanation
      });
      index += rule.search.length;
    }
  }

  return corrections;
}

app.listen(PORT, () => {
  console.log(`🚀 Server running on port ${PORT}`);
  console.log(`📋 使用内存存储，无需数据库`);
  console.log(`🔍 文本校对功能已启用`);
});