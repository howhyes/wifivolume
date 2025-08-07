const axios = require('axios');
const crypto = require('crypto');

class BaiduCorrector {
  constructor() {
    this.appId = process.env.BAIDU_APP_ID || '';
    this.apiKey = process.env.BAIDU_API_KEY || '';
    this.secretKey = process.env.BAIDU_SECRET_KEY || '';
    this.accessToken = null;
    this.tokenExpiresAt = 0;
    
    // 百度文本纠错API配置
    this.apiUrl = 'https://aip.baidubce.com/rpc/2.0/nlp/v1/ecnet';
    this.tokenUrl = 'https://aip.baidubce.com/oauth/2.0/token';
  }

  // 获取访问令牌
  async getAccessToken() {
    if (this.accessToken && Date.now() < this.tokenExpiresAt) {
      return this.accessToken;
    }

    if (!this.apiKey || !this.secretKey) {
      throw new Error('百度API密钥未配置');
    }

    try {
      const response = await axios.get(this.tokenUrl, {
        params: {
          grant_type: 'client_credentials',
          client_id: this.apiKey,
          client_secret: this.secretKey
        }
      });

      if (response.data.access_token) {
        this.accessToken = response.data.access_token;
        this.tokenExpiresAt = Date.now() + (response.data.expires_in * 1000) - 60000; // 提前1分钟过期
        return this.accessToken;
      } else {
        throw new Error('获取访问令牌失败');
      }
    } catch (error) {
      console.error('获取百度访问令牌失败:', error.response?.data || error.message);
      throw new Error('百度API认证失败');
    }
  }

  // 文本纠错
  async correctText(text) {
    if (!text || text.trim().length === 0) {
      return [];
    }

    // 限制文本长度（百度API限制）
    const maxLength = 512;
    const truncatedText = text.length > maxLength ? text.substring(0, maxLength) : text;

    try {
      const token = await this.getAccessToken();
      
      const response = await axios.post(
        `${this.apiUrl}?access_token=${token}`,
        {
          text: truncatedText
        },
        {
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json'
          }
        }
      );

      if (response.data.error_code) {
        throw new Error(response.data.error_msg || '百度API调用失败');
      }

      return this.formatCorrections(response.data, text);
    } catch (error) {
      console.error('百度文本纠错失败:', error.response?.data || error.message);
      
      // 如果百度API失败，返回空数组，使用备用规则匹配
      return [];
    }
  }

  // 格式化百度API返回结果为统一格式
  formatCorrections(baiduResult, originalText) {
    const corrections = [];
    
    if (!baiduResult.item || !baiduResult.item.vec_fragment) {
      return corrections;
    }

    const fragments = baiduResult.item.vec_fragment;
    
    for (const fragment of fragments) {
      if (fragment.begin_pos !== undefined && fragment.end_pos !== undefined) {
        const original = originalText.substring(fragment.begin_pos, fragment.end_pos);
        
        if (fragment.correct_frag && fragment.correct_frag !== original) {
          corrections.push({
            start: fragment.begin_pos,
            end: fragment.end_pos,
            type: this.inferErrorType(original, fragment.correct_frag),
            original: original,
            suggestion: fragment.correct_frag,
            explanation: fragment.correct_tip || '智能纠错建议',
            confidence: fragment.score || 0.8
          });
        }
      }
    }

    return corrections;
  }

  // 推断错误类型
  inferErrorType(original, corrected) {
    // 简单的错误类型推断逻辑
    if (original.length === corrected.length) {
      // 可能是错别字
      return 'spelling';
    } else if (original.includes('，') || original.includes('。') || original.includes('？') || original.includes('！')) {
      // 标点符号相关
      return 'punctuation';
    } else if (original.includes('的') || original.includes('地') || original.includes('得')) {
      // 的地得用法
      return 'grammar';
    } else {
      return 'expression';
    }
  }

  // 检查配置是否完整
  isConfigured() {
    return !!(this.apiKey && this.secretKey);
  }
}

module.exports = BaiduCorrector;