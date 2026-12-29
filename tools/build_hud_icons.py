import os

OUT = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/ui"
os.makedirs(OUT, exist_ok=True)

def write_svg(name, body):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">{body}</svg>\n')

def rabbit_svg(fur, ear_in, cheek, collar):
    return f'''
    <!-- Left & Right Ears -->
    <ellipse cx="32" cy="24" rx="10" ry="22" transform="rotate(-12 32 24)" fill="{fur}" stroke="#4a342e" stroke-width="3.5"/>
    <ellipse cx="32" cy="25" rx="5.5" ry="15" transform="rotate(-12 32 25)" fill="{ear_in}"/>
    <ellipse cx="64" cy="24" rx="10" ry="22" transform="rotate(12 64 24)" fill="{fur}" stroke="#4a342e" stroke-width="3.5"/>
    <ellipse cx="64" cy="25" rx="5.5" ry="15" transform="rotate(12 64 25)" fill="{ear_in}"/>
    <!-- Round Cute Head -->
    <circle cx="48" cy="56" r="27" fill="{fur}" stroke="#4a342e" stroke-width="3.5"/>
    <!-- Rosy Cheeks -->
    <ellipse cx="31" cy="61" rx="6" ry="4" fill="{cheek}" opacity="0.65"/>
    <ellipse cx="65" cy="61" rx="6" ry="4" fill="{cheek}" opacity="0.65"/>
    <!-- Big Sparkling Eyes -->
    <circle cx="37" cy="52" r="5.5" fill="#2d1a14"/>
    <circle cx="35.5" cy="50" r="2.1" fill="#ffffff"/>
    <circle cx="59" cy="52" r="5.5" fill="#2d1a14"/>
    <circle cx="57.5" cy="50" r="2.1" fill="#ffffff"/>
    <!-- Cute Pink Nose & Smile -->
    <ellipse cx="48" cy="59" rx="4.2" ry="3" fill="#f07288"/>
    <path d="M 42 64 Q 48 70 54 64" fill="none" stroke="#4a342e" stroke-width="2.8" stroke-linecap="round"/>
    <!-- Overalls / Collar accent -->
    <path d="M 30 78 Q 48 87 66 78 L 62 90 Q 48 94 34 90 Z" fill="{collar}" stroke="#4a342e" stroke-width="2.5"/>
    '''

write_svg("rabbit_white_icon.svg",  rabbit_svg("#ffffff", "#f9a4b8", "#f78fa7", "#e86c9a"))
write_svg("rabbit_golden_icon.svg", rabbit_svg("#f5c26b", "#f9a49c", "#f4886c", "#4da860"))
write_svg("rabbit_gray_icon.svg",   rabbit_svg("#b9c2cf", "#f5a6b8", "#f296a8", "#508cc4"))

write_svg("heart_icon.svg", '''
  <path d="M48 82 C48 82 14 58 14 34 C14 21 24 12 35 12 C42 12 46 16 48 21 C50 16 54 12 61 12 C72 12 82 21 82 34 C82 58 48 82 48 82 Z"
        fill="#ff4d6d" stroke="#ffffff" stroke-width="5" stroke-linejoin="round"/>
''')

write_svg("home_icon.svg", '''
  <polygon points="48,14 14,44 22,44 22,80 74,80 74,44 82,44" fill="#ffe6a7" stroke="#5a3825" stroke-width="4" stroke-linejoin="round"/>
  <polygon points="48,12 10,45 86,45" fill="#e53935" stroke="#5a3825" stroke-width="4" stroke-linejoin="round"/>
  <rect x="39" y="54" width="18" height="26" rx="8" fill="#52b788" stroke="#5a3825" stroke-width="3"/>
  <circle cx="72" cy="70" r="16" fill="#2dc653" stroke="#ffffff" stroke-width="4"/>
  <path d="M64 70 L70 76 L80 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
''')

write_svg("gear_icon.svg", '''
  <circle cx="48" cy="48" r="24" fill="none" stroke="#ffd54f" stroke-width="12" stroke-dasharray="10 9"/>
  <circle cx="48" cy="48" r="14" fill="#3a1c64" stroke="#ffd54f" stroke-width="6"/>
''')

write_svg("arrow_up.svg", '''
  <path d="M48 16 L80 54 H60 V80 H36 V54 H16 Z" fill="#ffffff" stroke="#2c1842" stroke-width="5" stroke-linejoin="round"/>
''')
write_svg("arrow_down.svg", '''
  <path d="M48 80 L16 42 H36 V16 H60 V42 H80 Z" fill="#ffffff" stroke="#2c1842" stroke-width="5" stroke-linejoin="round"/>
''')
write_svg("arrow_left.svg", '''
  <path d="M16 48 L54 16 V36 H80 V60 H54 V80 Z" fill="#ffffff" stroke="#2c1842" stroke-width="5" stroke-linejoin="round"/>
''')
write_svg("arrow_right.svg", '''
  <path d="M80 48 L42 80 V60 H16 V36 H42 V16 Z" fill="#ffffff" stroke="#2c1842" stroke-width="5" stroke-linejoin="round"/>
''')
write_svg("bolt_icon.svg", '''
  <path d="M55 10 L20 52 H44 L36 86 L76 40 H51 Z" fill="#ffe64d" stroke="#5a1c08" stroke-width="5" stroke-linejoin="round"/>
''')
write_svg("fly_icon.svg", '''
  <path d="M48 14 L70 42 H56 V64 L74 78 L48 70 L22 78 L40 64 V42 H26 Z" fill="#ffffff" stroke="#103b66" stroke-width="4.5" stroke-linejoin="round"/>
''')

print("GENERATED 12 CRISP WEB-SAFE SVG HUD ICONS!")
