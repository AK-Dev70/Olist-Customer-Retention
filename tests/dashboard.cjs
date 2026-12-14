// Lightweight DOM smoke test. Run with Node 18+ after pipeline.py.
const fs=require('node:fs'), vm=require('node:vm'),assert=require('node:assert/strict')
const code=fs.readFileSync('build/Dashboard.html','utf8').split('<script>')[1].split('</script>')[0]
const buttons=[],elements={}
const document={
 querySelector(q){if(q==='nav button')return buttons[0];return elements[q]??={innerHTML:'',selectedIndex:0,append:b=>buttons.push(b)}},
 querySelectorAll:q=>q==='nav button'?buttons:[],
 createElement:()=>({setAttribute(){},click(){this.onclick()}})
}
vm.runInNewContext(code,{document})
assert.equal(buttons.length,5)
for(const [i,b] of buttons.entries()){
 b.click()
 const text=elements['#report'].innerHTML
 assert(text.includes(['Completed quarters','Purchase frequency','Ratings and delivery','Category mix','Reconciliation'][i]))
 assert(!/NaN|undefined|Infinity/.test(text))
 if(i<3){
  const select=elements[['#metric','#view','#sort'][i]]
  const target=elements[['#plot','#heat','#regions'][i]]
  const before=target.innerHTML
  select.selectedIndex=1
  select.onchange()
  assert.notEqual(target.innerHTML,before)
  assert(!/NaN|undefined|Infinity/.test(target.innerHTML))
 }
}
console.log('All five views and three selectors passed.')
