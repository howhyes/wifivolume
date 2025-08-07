const express = require('express');
const app = express();

app.use(express.json());

app.post('/api/proofread', (req, res) => {
  console.log('收到请求:', req.body);
  try {
    const { text, title } = req.body;
    
    if (!text || !text.trim()) {
      return res.status(400).json({ error: '文本内容不能为空' });
    }

    const corrections = [];
    const testText = text.trim();
    
    // 简单的错别字检测
    if (testText.includes('以经')) {
      corrections.push({
        start: testText.indexOf('以经'),
        end: testText.indexOf('以经') + 2,
        type: 'spelling',
        original: '以经',
        suggestion: '已经',
        explanation: '常见错别字'
      });
    }

    res.json({
      success: true,
      documentId: '1',
      title: title || '未命名文档',
      corrections: corrections,
      summary: {
        totalCorrections: corrections.length,
        spelling: corrections.filter(c => c.type === 'spelling').length,
        grammar: corrections.filter(c => c.type === 'grammar').length,
        punctuation: corrections.filter(c => c.type === 'punctuation').length,
        expression: corrections.filter(c => c.type === 'expression').length
      }
    });
  } catch (error) {
    console.error('错误:', error);
    res.status(500).json({ error: error.message });
  }
});

app.listen(3006, () => {
  console.log('Debug server on port 3006');
});