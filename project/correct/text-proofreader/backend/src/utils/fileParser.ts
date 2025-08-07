import fs from 'fs';
import pdf from 'pdf-parse';
import mammoth from 'mammoth';

export async function extractTextFromFile(filePath: string): Promise<string> {
  const ext = filePath.toLowerCase().split('.').pop();
  
  try {
    switch (ext) {
      case 'txt':
        return fs.readFileSync(filePath, 'utf-8');
      
      case 'pdf':
        const pdfData = fs.readFileSync(filePath);
        const pdfResult = await pdf(pdfData);
        return pdfResult.text;
      
      case 'docx':
        const docxResult = await mammoth.extractRawText({ path: filePath });
        return docxResult.value;
      
      case 'doc':
        // 对于旧版doc文件，返回提示信息
        throw new Error('暂不支持.doc格式，请转换为.docx或.txt格式');
      
      default:
        throw new Error('不支持的文件格式');
    }
  } catch (error) {
    console.error('文件解析错误:', error);
    throw error;
  }
}

// 简单的文本清理函数
export function cleanText(text: string): string {
  return text
    .replace(/\s+/g, ' ') // 合并多余空格
    .replace(/\n{3,}/g, '\n\n') // 合并多余换行
    .trim();
}