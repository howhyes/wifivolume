import express from 'express';
import Document from '../models/Document';
import { cleanText } from '../utils/fileParser';

const router = express.Router();

// 校对文本接口
router.post('/', async (req, res) => {
  try {
    const { text, title } = req.body;
    
    if (!text || !text.trim()) {
      return res.status(400).json({ error: '文本内容不能为空' });
    }

    const cleanContent = cleanText(text);
    const corrections = await proofreadText(cleanContent);

    // 保存到数据库
    const document = new Document({
      title: title || '未命名文档',
      content: cleanContent,
      originalText: text,
      corrections: corrections
    });

    await document.save();

    res.json({
      success: true,
      documentId: document._id,
      title: document.title,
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
    console.error('校对处理错误:', error);
    res.status(500).json({ error: '校对处理失败' });
  }
});

// 获取校对结果
router.get('/:id', async (req, res) => {
  try {
    const document = await Document.findById(req.params.id);
    
    if (!document) {
      return res.status(404).json({ error: '文档未找到' });
    }

    res.json({
      success: true,
      document: document
    });
  } catch (error) {
    console.error('获取文档错误:', error);
    res.status(500).json({ error: '获取文档失败' });
  }
});

// 获取所有文档列表
router.get('/', async (req, res) => {
  try {
    const documents = await Document.find()
      .select('title createdAt corrections')
      .sort({ createdAt: -1 })
      .limit(50);

    const formattedDocuments = documents.map(doc => ({
      id: doc._id,
      title: doc.title,
      createdAt: doc.createdAt,
      totalCorrections: doc.corrections.length
    }));

    res.json({
      success: true,
      documents: formattedDocuments
    });
  } catch (error) {
    console.error('获取文档列表错误:', error);
    res.status(500).json({ error: '获取文档列表失败' });
  }
});

// 简单的校对引擎实现（模拟）
async function proofreadText(text: string): Promise<Array<any>> {
  const corrections = [];
  
  // 错别字检测（示例规则）
  const spellingErrors = [
    { pattern: /的的地/g, original: '的的地', suggestion: '的地', explanation: '重复使用了"的"' },
    { pattern: /以经/g, original: '以经', suggestion: '已经', explanation: '常见错别字' },
    { pattern: /时侯/g, original: '时侯', suggestion: '时候', explanation: '常见错别字' },
    { pattern: /因为所以/g, original: '因为所以', suggestion: '因为...所以...', explanation: '关联词搭配不当' }
  ];

  // 标点符号检测
  const punctuationErrors = [
    { pattern: /，。/g, original: '，。', suggestion: '。', explanation: '标点符号重复' },
    { pattern: /([。！？])\1{2,}/g, original: '!!!', suggestion: '!', explanation: '感叹号使用过多' }
  ];

  // 语法错误检测
  const grammarErrors = [
    { pattern: /被...所/g, original: '被...所', suggestion: '被...', explanation: '被动句式冗余' },
    { pattern: /很非常/g, original: '很非常', suggestion: '非常', explanation: '程度副词重复' }
  ];

  // 合并所有规则
  const allRules = [...spellingErrors, ...punctuationErrors, ...grammarErrors];

  for (const rule of allRules) {
    let match;
    while ((match = rule.pattern.exec(text)) !== null) {
      corrections.push({
        start: match.index,
        end: match.index + match[0].length,
        type: getErrorType(rule.explanation),
        original: rule.original,
        suggestion: rule.suggestion,
        explanation: rule.explanation
      });
    }
  }

  return corrections;
}

function getErrorType(explanation: string): string {
  if (explanation.includes('错别') || explanation.includes('字')) {
    return 'spelling';
  } else if (explanation.includes('标点')) {
    return 'punctuation';
  } else if (explanation.includes('语法') || explanation.includes('句式')) {
    return 'grammar';
  } else {
    return 'expression';
  }
}

export default router;