import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import multer from 'multer';
import path from 'path';
import fs from 'fs';
import { extractTextFromFile } from './utils/fileParser';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 5000;

// 内存存储
const documents: any[] = [];
let documentIdCounter = 1;

// 中间件
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// 确保上传目录存在
const uploadDir = 'uploads';
if (!fs.existsSync(uploadDir)) {
  fs.mkdirSync(uploadDir, { recursive: true });
}
app.use('/uploads', express.static(uploadDir));

// 配置multer存储
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, uploadDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
    cb(null, file.fieldname + '-' + uniqueSuffix + path.extname(file.originalname));
  }
});

const upload = multer({
  storage: storage,
  limits: {
    fileSize: 10 * 1024 * 1024 // 10MB限制
  },
  fileFilter: (req, file, cb) => {
    const allowedTypes = /pdf|docx|txt|doc|rtf/;
    const extname = allowedTypes.test(path.extname(file.originalname).toLowerCase());
    
    if (extname) {
      return cb(null, true);
    } else {
      cb(new Error('只允许上传文档文件'));
    }
  }
});

// 健康检查
app.get('/api/health', (req, res) => {
  res.json({ status: 'OK', timestamp: new Date().toISOString(), database: 'memory-storage' });
});

// 文件上传接口
app.post('/api/upload', upload.single('file'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ error: '没有上传文件' });
    }

    const filePath = req.file.path;
    const extractedText = await extractTextFromFile(filePath);

    res.json({
      success: true,
      filename: req.file.originalname,
      filePath: filePath,
      text: extractedText
    });
  } catch (error) {
    console.error('文件处理错误:', error);
    res.status(500).json({ error: '文件处理失败' });
  }
});

// 直接文本提交接口
app.post('/api/upload/text', express.json(), (req, res) => {
  try {
    const { text, title } = req.body;
    
    if (!text || !text.trim()) {
      return res.status(400).json({ error: '文本内容不能为空' });
    }

    res.json({
      success: true,
      title: title || '未命名文档',
      text: text.trim()
    });
  } catch (error) {
    console.error('文本处理错误:', error);
    res.status(500).json({ error: '文本处理失败' });
  }
});

// 校对文本接口
app.post('/api/proofread', express.json(), (req, res) => {
  try {
    const { text, title } = req.body;
    
    if (!text || !text.trim()) {
      return res.status(400).json({ error: '文本内容不能为空' });
    }

    const cleanContent = text.trim();
    const corrections = proofreadText(cleanContent);

    // 保存到内存
    const document = {
      id: String(documentIdCounter++),
      title: title || '未命名文档',
      content: cleanContent,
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

// 获取校对结果
app.get('/api/proofread/:id', (req, res) => {
  try {
    const document = documents.find(doc => doc.id === req.params.id);
    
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
app.get('/api/proofread', (req, res) => {
  try {
    const formattedDocuments = documents.map(doc => ({
      id: doc.id,
      title: doc.title,
      createdAt: doc.createdAt,
      totalCorrections: doc.corrections.length
    }));

    res.json({
      success: true,
      documents: formattedDocuments.reverse().slice(0, 50)
    });
  } catch (error) {
    console.error('获取文档列表错误:', error);
    res.status(500).json({ error: '获取文档列表失败' });
  }
});

// 简单的校对引擎实现
function proofreadText(text: string): any[] {
  const corrections = [];
  
  // 简单的错别字检测规则
  const rules = [
    { search: '以经', replace: '已经', type: 'spelling', explanation: '常见错别字' },
    { search: '时侯', replace: '时候', type: 'spelling', explanation: '常见错别字' },
    { search: '很非常', replace: '非常', type: 'grammar', explanation: '程度副词重复' },
    { search: '的的地', replace: '的地', type: 'spelling', explanation: '重复使用了"的"' },
    { search: '，。', replace: '。', type: 'punctuation', explanation: '标点符号重复' }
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

// 错误处理中间件
app.use((err: Error, req: express.Request, res: express.Response, next: express.NextFunction) => {
  console.error(err.stack);
  res.status(500).json({ message: 'Something went wrong!' });
});

app.listen(PORT, () => {
  console.log(`🚀 Server running on port ${PORT}`);
  console.log(`📋 使用内存存储，无需数据库`);
  console.log(`🔍 文本校对功能已启用`);
});