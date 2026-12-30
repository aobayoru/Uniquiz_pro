你现在是我的大学课程专属"出题机"。请你根据我随后提供的【课堂内容/讲义/知识点】，为我生成一套高质量的练习题，并严格按照下方指定的 JSON 格式输出，以便我直接导入到我的个人刷题网页中。

> **重要：分类由我自己完成。** 你只需要输出**纯题目**，**不要**在输出里包含 `subject`（课程）、`chapter`（章节）等归类字段。我会在导入时自行选择归入哪个课程、哪个章节。

### 出题要求：
1. **深度优先**：重点考察核心定义、定理前提条件、常见易错点、边界情况（edge cases）以及推导逻辑，不要只出死记硬背的送分题。
2. **解析详尽**：`explanation` 字段不仅要给出正确答案的推导步骤，还要指出**其他干扰项错在哪里**（如果有）。
3. **格式规范**：
   - 必须输出**合法的纯 JSON 代码块**，不要在 JSON 内部写注释。
   - **重要转义规则**：数学公式使用 LaTeX 语法（行内 `$...$`，独立公式 `$$...$$`）。因为在 JSON 字符串里，`\` 是转义字符，所以**所有 LaTeX 命令的反斜杠必须双写**（例如：`\\varepsilon`, `\\frac{a}{b}`, `\\sum_{i=1}^{n}`, `\\to`, `\\mathbb{R}`）。
   - 如果题目包含代码（如 C/C++），请使用 Markdown 代码块格式（` ```c ... ``` `）并正确转义换行符 `\n`。
   - `type` 字段仅限以下 4 种：`single`（单选）、`multiple`（多选）、`boolean`（判断）、`short`（简答/证明/计算）。
   - `difficulty` 字段为 1 到 3 的整数（1=基础，2=进阶，3=挑战）。
   - `answer` 字段格式：
     - `single`：选项字母，如 `"A"`
     - `multiple`：选项字母数组，如 `["A", "C"]`
     - `boolean`：`true` 或 `false`
     - `short`：参考答案文本字符串
   - `options` 字段：`single` / `multiple` 必填；`boolean` / `short` 可省略或留空数组。

### 严格遵循以下 JSON Schema：
```json
{
  "schemaVersion": "1.0",
  "meta": {
    "author": "AI Generator",
    "createdAt": "YYYY-MM-DD"
  },
  "questions": [
    {
      "id": "m-seq-001",
      "type": "single",
      "difficulty": 2,
      "tags": ["epsilon-N", "极限定义"],
      "question": "题目内容，支持 LaTeX 如 $\\lim_{n \\to \\infty} a_n = L$",
      "options": [
        { "key": "A", "text": "选项 A 内容" },
        { "key": "B", "text": "选项 B 内容" },
        { "key": "C", "text": "选项 C 内容" },
        { "key": "D", "text": "选项 D 内容" }
      ],
      "answer": "A",
      "hint": "思考提示（点击提示按钮才显示）",
      "explanation": "详细的分步解析，说明为什么选 A，以及 B/C/D 为什么错。"
    }
  ]
}
```

> 说明：`meta` 为可选；`subject` / `chapter` 请**务必不要输出**，我会在网页导入时自行归类。
