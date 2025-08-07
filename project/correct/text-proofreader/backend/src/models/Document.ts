import mongoose, { Schema, Document } from 'mongoose';

export interface IDocument extends Document {
  title: string;
  content: string;
  originalText: string;
  corrections: Array<{
    start: number;
    end: number;
    type: 'spelling' | 'grammar' | 'punctuation' | 'expression';
    original: string;
    suggestion: string;
    explanation: string;
  }>;
  filePath?: string;
  fileType?: string;
  createdAt: Date;
  updatedAt: Date;
}

const DocumentSchema: Schema = new Schema({
  title: { type: String, required: true },
  content: { type: String, required: true },
  originalText: { type: String, required: true },
  corrections: [{
    start: { type: Number, required: true },
    end: { type: Number, required: true },
    type: { 
      type: String, 
      enum: ['spelling', 'grammar', 'punctuation', 'expression'],
      required: true 
    },
    original: { type: String, required: true },
    suggestion: { type: String, required: true },
    explanation: { type: String, required: true }
  }],
  filePath: String,
  fileType: String,
  createdAt: { type: Date, default: Date.now },
  updatedAt: { type: Date, default: Date.now }
});

export default mongoose.model<IDocument>('Document', DocumentSchema);