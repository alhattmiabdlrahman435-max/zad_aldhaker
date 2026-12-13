import re
import os
import sys

def parse_jawame(input_path, output_path):
    if not os.path.exists(input_path):
        print(f"Error: {input_path} does not exist. Please create it first.")
        return False
        
    with open(input_path, 'r', encoding='utf-8') as f:
        content = f.read()
        
    # Normalize line endings
    content = content.replace('\r\n', '\n')
    
    # Locate the section headers
    # Match pattern: 01, followed by 01, followed by a number
    pattern = r'(?:^|\n)\s*01\s*\n\s*01\s*\n\s*(\d+)\s*\n'
    matches = list(re.finditer(pattern, content))
    
    parsed_sections = []
    
    # 1. Parse introduction (everything before the first section marker)
    intro_end = matches[0].start() if matches else len(content)
    intro_text = content[:intro_end].strip()
    if intro_text.startswith("جوامع الدعاء"):
        intro_text = intro_text[len("جوامع الدعاء"):].strip()
        
    if intro_text:
        parsed_sections.append(('جوامع الدعاء - المقدمة', intro_text))
        
    # 2. Parse numbered sections
    for i, match in enumerate(matches):
        section_num = match.group(1)
        start_pos = match.end()
        end_pos = matches[i+1].start() if i + 1 < len(matches) else len(content)
        section_text = content[start_pos:end_pos].strip()
        if section_text:
            parsed_sections.append((f'جوامع الدعاء - القسم {int(section_num)}', section_text))
            
    # Build the ZekrModel list
    adhkar_items = []
    item_id = 1
    
    for section_name, section_text in parsed_sections:
        # Split section text by double newlines or empty lines
        prayers = re.split(r'\n\s*\n', section_text)
        for prayer in prayers:
            prayer = prayer.strip()
            if not prayer:
                continue
            if prayer.isdigit():
                continue
            # Double check inside the prayer: sometimes some lines inside are empty, let's normalize
            lines = [line.strip() for line in prayer.split('\n') if line.strip()]
            prayer_clean = " \n ".join(lines)
            
            adhkar_items.append({
                'id': item_id,
                'section': section_name,
                'text': prayer_clean
            })
            item_id += 1
            
    # Write the output file
    with open(output_path, 'w', encoding='utf-8') as out_f:
        out_f.write("import '../models/zekr_model.dart';\n\n")
        out_f.write("final List<ZekrModel> jawameAdhkar = [\n")
        for item in adhkar_items:
            escaped_text = item['text'].replace('"', '\\"').replace('\n', '\\n')
            out_f.write("  const ZekrModel(\n")
            out_f.write(f"    id: {item['id']},\n")
            out_f.write(f"    section: '{item['section']}',\n")
            out_f.write(f"    text: \"{escaped_text}\",\n")
            out_f.write("    repeat: 1,\n")
            out_f.write("  ),\n")
        out_f.write("];\n")
        
    print(f"Success! Parsed {len(parsed_sections)} sections, total {len(adhkar_items)} prayers.")
    print(f"Output written to {output_path}")
    return True

if __name__ == '__main__':
    # Force UTF-8 stdout
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except:
        pass
    parse_jawame('jawame.txt', 'lib/data/jawame_adhkar.dart')
