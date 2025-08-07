const text = "这是一个测试文本，以经发现错别字。";

function proofreadText(text) {
  const corrections = [];
  
  const rules = [
    { search: '以经', replace: '已经', type: 'spelling', explanation: '常见错别字' }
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

console.log('Input:', text);
console.log('Corrections:', proofreadText(text));