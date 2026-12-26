// Dibuat otomatis dari manifest Workout Guide (Bryl Lim, https://github.com/bryllim/workout-guide) dan Everkinetic.
// Ilustrasinya CC BY-SA 4.0, lihat Resources/jarvis/gerakan/ATRIBUSI.txt. Petunjuk bahasa Indonesia ditulis untuk Jagaku.
enum GerakanData {
    /// slug|nama|otot utama|otot lain|alat
    static let daftar = """
    bench-press|Bench Press|Chest|Triceps,Shoulders|Barbell
    incline-bench-press|Incline Bench Press|Chest|Shoulders,Triceps|Barbell
    incline-dumbbell-press|Incline Dumbbell Press|Chest|Shoulders,Triceps|Dumbbell
    dumbbell-bench-press|Dumbbell Bench Press|Chest|Triceps,Shoulders|Dumbbell
    decline-bench-press|Decline Bench Press|Chest|Triceps,Shoulders|Barbell
    machine-chest-press|Machine Chest Press|Chest|Triceps,Shoulders|Machine
    pec-deck|Pec Deck|Chest|Shoulders|Machine
    cable-fly|Cable Fly|Chest|Shoulders|Cable
    push-up|Push-up|Chest|Triceps,Core|Bodyweight
    weighted-push-up|Weighted Push-up|Chest|Triceps,Core|Bodyweight
    overhead-press|Overhead Press|Shoulders|Triceps|Barbell
    seated-dumbbell-press|Dumbbell Seated Shoulder Press|Shoulders|Triceps|Dumbbell
    arnold-press|Arnold Press|Shoulders|Triceps|Dumbbell
    lateral-raise|Lateral Raise|Shoulders|Upper Back|Dumbbell
    cable-lateral-raise|Cable Lateral Raise|Shoulders|Upper Back|Cable
    front-raise|Front Raise|Shoulders|Chest|Dumbbell
    rear-delt-fly|Rear Delt Fly|Rear Delts|Upper Back|Dumbbell
    reverse-pec-deck|Reverse Pec Deck|Rear Delts|Upper Back|Machine
    face-pull|Face Pull|Upper Back|Rear Delts,Shoulders|Cable
    upright-row|Upright Row|Shoulders|Upper Back,Biceps|Barbell
    deadlift|Deadlift|Posterior Chain|Back,Grip|Barbell
    romanian-deadlift|Romanian Deadlift|Hamstrings|Glutes,Lower Back|Barbell
    barbell-row|Barbell Row|Back|Biceps,Rear Delts|Barbell
    t-bar-row|T-Bar Row|Back|Biceps,Rear Delts|Machine
    dumbbell-bent-over-row|Dumbbell Bent Over Row|Back|Biceps,Rear Delts|Dumbbell
    one-arm-dumbbell-row|One-Arm Dumbbell Row|Back|Biceps|Dumbbell
    chest-supported-row|Chest Supported Row|Back|Biceps,Rear Delts|Machine
    seated-row|Seated Cable Row|Back|Biceps,Rear Delts|Cable
    machine-row|Machine Row|Back|Biceps|Machine
    lat-pulldown|Lat Pulldown|Lats|Biceps|Cable
    close-grip-lat-pulldown|Close-Grip Lat Pulldown|Lats|Biceps|Cable
    straight-arm-pulldown|Straight-Arm Pulldown|Lats|Core|Cable
    pull-up|Pull-up|Lats|Biceps,Core|Bodyweight
    assisted-pull-up|Assisted Pull-up|Lats|Biceps|Machine
    weighted-pull-up|Weighted Pull-up|Lats|Biceps|Bodyweight
    chin-up|Chin-up|Biceps|Lats|Bodyweight
    shrug|Barbell Shrug|Upper Back|Forearms|Barbell
    squat|Squat|Quads|Glutes,Core|Barbell
    front-squat|Front Squat|Quads|Core,Glutes|Barbell
    hack-squat|Hack Squat|Quads|Glutes|Machine
    leg-press|Leg Press|Quads|Glutes,Hamstrings|Machine
    bulgarian-split-squat|Bulgarian Split Squat|Quads|Glutes,Core|Dumbbell
    walking-lunge|Walking Lunge|Quads|Glutes,Hamstrings|Dumbbell
    step-up|Step-Up|Quads|Glutes|Dumbbell
    leg-extension|Leg Extension|Quads||Machine
    leg-curl|Leg Curl|Hamstrings|Calves|Machine
    seated-leg-curl|Seated Leg Curl|Hamstrings|Calves|Machine
    hip-thrust|Hip Thrust|Glutes|Hamstrings|Barbell
    glute-bridge|Glute Bridge|Glutes|Hamstrings|Bodyweight
    good-morning|Good Morning|Hamstrings|Glutes,Lower Back|Barbell
    standing-calf-raise|Standing Calf Raise|Calves||Machine
    seated-calf-raise|Seated Calf Raise|Calves||Machine
    bicep-curl|Bicep Curl|Biceps|Forearms|Dumbbell
    hammer-curl|Hammer Curl|Biceps|Forearms|Dumbbell
    preacher-curl|Preacher Curl|Biceps|Forearms|Machine
    cable-curl|Cable Curl|Biceps|Forearms|Cable
    reverse-curl|Reverse Curl|Forearms|Biceps|Barbell
    wrist-curl|Wrist Curl|Forearms||Barbell
    tricep-pushdown|Tricep Pushdown|Triceps|Shoulders|Cable
    overhead-tricep-extension|Overhead Tricep Extension|Triceps|Shoulders|Cable
    skull-crusher|Skull Crusher|Triceps|Shoulders|Barbell
    close-grip-bench-press|Close-Grip Bench Press|Triceps|Chest,Shoulders|Barbell
    dip|Dip|Triceps|Chest,Shoulders|Bodyweight
    assisted-dip|Assisted Dip|Triceps|Chest|Machine
    plank|Plank|Core|Shoulders|Bodyweight
    side-plank|Side Plank|Core|Shoulders|Bodyweight
    hanging-leg-raise|Hanging Leg Raise|Core|Grip|Bodyweight
    cable-crunch|Cable Crunch|Core||Cable
    ab-wheel|Ab Wheel Rollout|Core|Shoulders|Bodyweight
    running|Running|Legs|Cardio|Cardio
    walking|Walking|Legs|Cardio|Cardio
    cycling|Cycling|Legs|Cardio|Cardio
    rowing|Rowing|Back|Legs,Cardio|Cardio
    stair-climber|Stair Climber|Legs|Cardio|Cardio
    dumbbell-fly|Dumbbell Fly|Chest|Shoulders|Dumbbell
    incline-cable-fly|Incline Cable Fly|Chest|Shoulders|Cable
    decline-dumbbell-press|Decline Dumbbell Press|Chest|Triceps,Shoulders|Dumbbell
    smith-machine-bench-press|Smith Machine Bench Press|Chest|Triceps,Shoulders|Machine
    landmine-press|Landmine Press|Shoulders|Chest,Triceps|Barbell
    chest-dip|Chest Dip|Chest|Triceps,Shoulders|Bodyweight
    weighted-dip|Weighted Dip|Triceps|Chest,Shoulders|Bodyweight
    machine-shoulder-press|Machine Shoulder Press|Shoulders|Triceps|Machine
    standing-dumbbell-press|Standing Dumbbell Press|Shoulders|Triceps,Core|Dumbbell
    push-press|Push Press|Shoulders|Triceps,Quads|Barbell
    machine-lateral-raise|Machine Lateral Raise|Shoulders|Upper Back|Machine
    cable-front-raise|Cable Front Raise|Shoulders|Chest|Cable
    plate-front-raise|Plate Front Raise|Shoulders|Chest|Plate
    bent-over-rear-delt-raise|Bent-Over Rear Delt Raise|Rear Delts|Upper Back|Dumbbell
    cable-rear-delt-fly|Cable Rear Delt Fly|Rear Delts|Upper Back|Cable
    pendlay-row|Pendlay Row|Back|Biceps,Rear Delts|Barbell
    inverted-row|Inverted Row|Back|Biceps,Core|Bodyweight
    meadows-row|Meadows Row|Back|Biceps,Rear Delts|Barbell
    single-arm-cable-row|Single-Arm Cable Row|Back|Biceps,Rear Delts|Cable
    wide-grip-lat-pulldown|Wide-Grip Lat Pulldown|Lats|Biceps|Cable
    neutral-grip-pull-up|Neutral-Grip Pull-up|Lats|Biceps,Core|Bodyweight
    assisted-chin-up|Assisted Chin-up|Biceps|Lats|Machine
    weighted-chin-up|Weighted Chin-up|Biceps|Lats|Bodyweight
    rack-pull|Rack Pull|Back|Glutes,Hamstrings|Barbell
    back-extension|Back Extension|Lower Back|Glutes,Hamstrings|Bodyweight
    dumbbell-shrug|Dumbbell Shrug|Upper Back|Forearms|Dumbbell
    goblet-squat|Goblet Squat|Quads|Glutes,Core|Dumbbell
    smith-machine-squat|Smith Machine Squat|Quads|Glutes,Core|Machine
    belt-squat|Belt Squat|Quads|Glutes|Machine
    sumo-deadlift|Sumo Deadlift|Posterior Chain|Glutes,Quads|Barbell
    trap-bar-deadlift|Trap Bar Deadlift|Posterior Chain|Quads,Grip|Barbell
    lying-leg-curl|Lying Leg Curl|Hamstrings|Calves|Machine
    nordic-hamstring-curl|Nordic Hamstring Curl|Hamstrings|Glutes,Calves|Bodyweight
    single-leg-romanian-deadlift|Single-Leg Romanian Deadlift|Hamstrings|Glutes,Core|Dumbbell
    reverse-lunge|Reverse Lunge|Quads|Glutes,Hamstrings|Dumbbell
    split-squat|Split Squat|Quads|Glutes,Core|Dumbbell
    cable-kickback|Cable Kickback|Glutes|Hamstrings|Cable
    hip-abduction-machine|Hip Abduction Machine|Glutes|Core|Machine
    single-leg-glute-bridge|Single-Leg Glute Bridge|Glutes|Hamstrings|Bodyweight
    barbell-glute-bridge|Barbell Glute Bridge|Glutes|Hamstrings,Core|Barbell
    dumbbell-glute-bridge|Dumbbell Glute Bridge|Glutes|Hamstrings,Core|Dumbbell
    dumbbell-hip-thrust|Dumbbell Hip Thrust|Glutes|Hamstrings|Dumbbell
    smith-machine-hip-thrust|Smith Machine Hip Thrust|Glutes|Hamstrings,Core|Machine
    smith-machine-romanian-deadlift|Smith Machine Romanian Deadlift|Hamstrings|Glutes,Lower Back|Machine
    dumbbell-romanian-deadlift|Dumbbell Romanian Deadlift|Hamstrings|Glutes,Lower Back|Dumbbell
    kettlebell-romanian-deadlift|Kettlebell Romanian Deadlift|Hamstrings|Glutes,Lower Back|Kettlebell
    cable-pull-through|Cable Pull-Through|Glutes|Hamstrings,Lower Back|Cable
    machine-glute-kickback|Machine Glute Kickback|Glutes|Hamstrings|Machine
    cable-standing-hip-abduction|Cable Standing Hip Abduction|Glutes|Core|Cable
    cable-standing-hip-adduction|Cable Standing Hip Adduction|Adductors|Core,Glutes|Cable
    hip-adduction-machine|Hip Adduction Machine|Adductors|Core|Machine
    smith-machine-bulgarian-split-squat|Smith Machine Bulgarian Split Squat|Quads|Glutes,Core|Machine
    smith-machine-reverse-lunge|Smith Machine Reverse Lunge|Quads|Glutes,Hamstrings|Machine
    smith-machine-split-squat|Smith Machine Split Squat|Quads|Glutes,Core|Machine
    heel-elevated-goblet-squat|Heel-Elevated Goblet Squat|Quads|Glutes,Core|Dumbbell
    dumbbell-sumo-squat|Dumbbell Sumo Squat|Glutes|Quads,Adductors|Dumbbell
    dumbbell-sumo-deadlift|Dumbbell Sumo Deadlift|Posterior Chain|Glutes,Quads|Dumbbell
    front-foot-elevated-split-squat|Front-Foot Elevated Split Squat|Quads|Glutes,Core|Dumbbell
    deficit-reverse-lunge|Deficit Reverse Lunge|Glutes|Quads,Hamstrings|Dumbbell
    dumbbell-lateral-lunge|Dumbbell Lateral Lunge|Quads|Glutes,Adductors|Dumbbell
    dumbbell-curtsy-lunge|Dumbbell Curtsy Lunge|Glutes|Quads,Hamstrings|Dumbbell
    landmine-squat|Landmine Squat|Quads|Glutes,Core|Barbell
    landmine-romanian-deadlift|Landmine Romanian Deadlift|Hamstrings|Glutes,Lower Back|Barbell
    kettlebell-swing|Kettlebell Swing|Glutes|Hamstrings,Core|Kettlebell
    glute-focused-back-extension|Glute-Focused Back Extension|Glutes|Hamstrings,Lower Back|Bodyweight
    reverse-hyperextension|Reverse Hyperextension|Glutes|Hamstrings,Lower Back|Machine
    donkey-calf-raise|Donkey Calf Raise|Calves||Machine
    leg-press-calf-raise|Leg Press Calf Raise|Calves||Machine
    wall-sit|Wall Sit|Quads|Glutes,Core|Bodyweight
    jump-squat|Jump Squat|Quads|Glutes,Calves|Bodyweight
    incline-dumbbell-curl|Incline Dumbbell Curl|Biceps|Forearms|Dumbbell
    concentration-curl|Concentration Curl|Biceps|Forearms|Dumbbell
    ez-bar-curl|EZ-Bar Curl|Biceps|Forearms|Barbell
    spider-curl|Spider Curl|Biceps|Forearms|Dumbbell
    rope-hammer-curl|Rope Hammer Curl|Biceps|Forearms|Cable
    drag-curl|Drag Curl|Biceps|Forearms|Barbell
    rope-tricep-pushdown|Rope Tricep Pushdown|Triceps|Shoulders|Cable
    dumbbell-skull-crusher|Two Dumbbell Skullcrusher|Triceps|Shoulders|Dumbbell
    single-dumbbell-skullcrusher|Single Dumbbell Skullcrusher|Triceps|Shoulders|Dumbbell
    dumbbell-overhead-tricep-extension|Dumbbell Overhead Tricep Extension|Triceps|Shoulders|Dumbbell
    single-arm-dumbbell-tricep-extension|Single Arm Dumbbell Tricep Extension|Triceps|Shoulders|Dumbbell
    bench-dip|Bench Dip|Triceps|Chest,Shoulders|Bodyweight
    tricep-kickback|Tricep Kickback|Triceps|Shoulders|Dumbbell
    wrist-extension|Wrist Extension|Forearms||Dumbbell
    farmer-carry|Farmer Carry|Forearms|Upper Back,Core|Dumbbell
    crunch|Crunch|Core||Bodyweight
    reverse-crunch|Reverse Crunch|Core||Bodyweight
    russian-twist|Russian Twist|Core|Shoulders|Bodyweight
    bicycle-crunch|Bicycle Crunch|Core|Legs|Bodyweight
    mountain-climber|Mountain Climber|Core|Shoulders,Legs|Bodyweight
    dead-bug|Dead Bug|Core|Legs|Bodyweight
    bird-dog|Bird Dog|Core|Glutes,Shoulders|Bodyweight
    pallof-press|Pallof Press|Core|Shoulders|Cable
    cable-woodchop|Cable Woodchop|Core|Shoulders|Cable
    half-kneeling-pallof-press|Half-Kneeling Pallof Press|Core|Glutes,Shoulders|Cable
    cable-pallof-hold|Cable Pallof Hold|Core|Glutes,Shoulders|Cable
    hanging-knee-raise|Hanging Knee Raise|Core|Grip|Pull-up Bar
    captains-chair-knee-raise|Captain's Chair Knee Raise|Core|Shoulders|Machine
    decline-sit-up|Decline Sit-Up|Core|Quads|Bench
    weighted-crunch|Weighted Crunch|Core||Plate
    weighted-russian-twist|Weighted Russian Twist|Core|Shoulders|Dumbbell
    dumbbell-side-bend|Dumbbell Side Bend|Core|Grip|Dumbbell
    elliptical|Elliptical|Legs|Cardio|Cardio
    swimming|Swimming|Back|Shoulders,Cardio|Cardio
    jump-rope|Jump Rope|Calves|Cardio,Shoulders|Cardio
    assault-bike|Assault Bike|Legs|Cardio,Shoulders|Cardio
    skierg|SkiErg|Back|Triceps,Core|Cardio
    hiking|Hiking|Legs|Glutes,Cardio|Cardio
    treadmill-incline-walk|Treadmill Incline Walk|Legs|Glutes,Cardio|Cardio
    battle-ropes|Battle Ropes|Shoulders|Core,Cardio|Cardio
    incline-push-up|Incline Push-up|Chest|Triceps,Shoulders|Bodyweight
    knee-push-up|Knee Push-up|Chest|Triceps,Shoulders|Bodyweight
    wide-push-up|Wide Push-up|Chest|Shoulders,Triceps|Bodyweight
    diamond-push-up|Diamond Push-up|Triceps|Chest,Shoulders|Bodyweight
    decline-push-up|Decline Push-up|Chest|Shoulders,Triceps|Bodyweight
    pike-push-up|Pike Push-up|Shoulders|Triceps,Chest|Bodyweight
    feet-elevated-pike-push-up|Feet-Elevated Pike Push-up|Shoulders|Triceps,Chest|Bodyweight
    archer-push-up|Archer Push-up|Chest|Triceps,Shoulders|Bodyweight
    typewriter-push-up|Typewriter Push-up|Chest|Triceps,Shoulders|Bodyweight
    explosive-push-up|Explosive Push-up|Chest|Triceps,Shoulders|Bodyweight
    hindu-push-up|Hindu Push-up|Chest|Shoulders,Triceps|Bodyweight
    scapular-push-up|Scapular Push-up|Upper Back|Chest,Shoulders|Bodyweight
    push-up-shoulder-tap|Push-up Shoulder Tap|Core|Chest,Shoulders|Bodyweight
    wall-push-up|Wall Push-up|Chest|Triceps,Shoulders|Wall
    wall-walk|Wall Walk|Shoulders|Core,Chest|Wall
    wall-handstand-push-up|Wall Handstand Push-up|Shoulders|Triceps,Core|Wall
    handstand-push-up|Handstand Push-up|Shoulders|Triceps,Core|Bodyweight
    chair-dip|Chair Dip|Triceps|Chest,Shoulders|Chair
    doorway-row|Doorway Row|Back|Biceps,Upper Back|Doorway
    towel-row|Towel Row|Back|Biceps,Upper Back|Towel
    prone-y-raise|Prone Y Raise|Upper Back|Rear Delts,Shoulders|Bodyweight
    prone-t-raise|Prone T Raise|Upper Back|Rear Delts,Shoulders|Bodyweight
    superman|Superman|Lower Back|Glutes,Upper Back|Bodyweight
    superman-hold|Superman Hold|Lower Back|Glutes,Upper Back|Bodyweight
    reverse-snow-angel|Reverse Snow Angel|Upper Back|Rear Delts,Lower Back|Bodyweight
    dead-hang|Dead Hang|Forearms|Lats,Shoulders|Pull-up Bar
    active-hang|Active Hang|Lats|Upper Back,Forearms|Pull-up Bar
    scapular-pull-up|Scapular Pull-up|Lats|Upper Back,Forearms|Pull-up Bar
    negative-pull-up|Negative Pull-up|Lats|Biceps,Upper Back|Pull-up Bar
    commando-pull-up|Commando Pull-up|Lats|Biceps,Upper Back|Pull-up Bar
    l-sit-pull-up|L-Sit Pull-up|Lats|Biceps,Core|Pull-up Bar
    towel-pull-up|Towel Pull-up|Lats|Biceps,Forearms|Towel
    bodyweight-squat|Bodyweight Squat|Quads|Glutes,Hamstrings|Bodyweight
    pistol-squat|Pistol Squat|Quads|Glutes,Hamstrings|Bodyweight
    assisted-pistol-squat|Assisted Pistol Squat|Quads|Glutes,Hamstrings|Bodyweight
    shrimp-squat|Shrimp Squat|Quads|Glutes,Hamstrings|Bodyweight
    cossack-squat|Cossack Squat|Quads|Glutes,Hamstrings|Bodyweight
    sissy-squat|Sissy Squat|Quads|Core,Calves|Bodyweight
    forward-lunge|Forward Lunge|Quads|Glutes,Hamstrings|Bodyweight
    lateral-lunge|Lateral Lunge|Quads|Glutes,Hamstrings|Bodyweight
    curtsy-lunge|Curtsy Lunge|Glutes|Quads,Hamstrings|Bodyweight
    skater-squat|Skater Squat|Quads|Glutes,Hamstrings|Bodyweight
    single-leg-box-squat|Single-Leg Box Squat|Quads|Glutes,Hamstrings|Box
    step-down|Step-Down|Quads|Glutes,Hamstrings|Box
    calf-raise|Calf Raise|Calves||Bodyweight
    single-leg-calf-raise|Single-Leg Calf Raise|Calves|Core|Bodyweight
    glute-bridge-march|Glute Bridge March|Glutes|Hamstrings,Core|Bodyweight
    frog-pump|Frog Pump|Glutes|Hamstrings|Bodyweight
    donkey-kick|Donkey Kick|Glutes|Hamstrings,Core|Bodyweight
    fire-hydrant|Fire Hydrant|Glutes|Core|Bodyweight
    clamshell|Clamshell|Glutes|Core|Bodyweight
    hip-airplane|Hip Airplane|Glutes|Hamstrings,Core|Bodyweight
    side-lying-hip-abduction|Side-Lying Hip Abduction|Glutes|Core|Bodyweight
    side-lying-leg-raise|Side-Lying Leg Raise|Glutes|Core|Bodyweight
    lying-hamstring-walkout|Lying Hamstring Walkout|Hamstrings|Glutes,Core|Bodyweight
    towel-hamstring-curl|Towel Hamstring Curl|Hamstrings|Glutes,Core|Towel
    stability-ball-hamstring-curl|Stability Ball Hamstring Curl|Hamstrings|Glutes,Core|Stability Ball
    banded-glute-bridge|Banded Glute Bridge|Glutes|Hamstrings,Core|Resistance Band
    banded-hip-thrust|Banded Hip Thrust|Glutes|Hamstrings,Core|Resistance Band
    banded-frog-pump|Banded Frog Pump|Glutes|Hamstrings|Resistance Band
    banded-clamshell|Banded Clamshell|Glutes|Core|Resistance Band
    banded-lateral-walk|Banded Lateral Walk|Glutes|Quads,Core|Resistance Band
    banded-monster-walk|Banded Monster Walk|Glutes|Quads,Hamstrings|Resistance Band
    banded-squat|Banded Squat|Quads|Glutes,Hamstrings|Resistance Band
    banded-donkey-kick|Banded Donkey Kick|Glutes|Hamstrings,Core|Resistance Band
    banded-fire-hydrant|Banded Fire Hydrant|Glutes|Core|Resistance Band
    banded-kickback|Banded Kickback|Glutes|Hamstrings,Core|Resistance Band
    banded-standing-hip-abduction|Banded Standing Hip Abduction|Glutes|Core|Resistance Band
    banded-seated-hip-abduction|Banded Seated Hip Abduction|Glutes|Core|Resistance Band
    band-pull-apart|Band Pull-Apart|Upper Back|Rear Delts,Shoulders|Resistance Band
    banded-face-pull|Banded Face Pull|Upper Back|Rear Delts,Shoulders|Resistance Band
    banded-row|Banded Row|Back|Biceps,Upper Back|Resistance Band
    banded-lat-pulldown|Banded Lat Pulldown|Lats|Biceps,Core|Resistance Band
    banded-pallof-press|Banded Pallof Press|Core|Glutes,Shoulders|Resistance Band
    banded-woodchop|Banded Woodchop|Core|Shoulders,Glutes|Resistance Band
    banded-dead-bug|Banded Dead Bug|Core|Glutes,Shoulders|Resistance Band
    hollow-body-hold|Hollow Body Hold|Core|Quads|Bodyweight
    hollow-rock|Hollow Rock|Core|Quads|Bodyweight
    v-up|V-Up|Core|Quads|Bodyweight
    flutter-kick|Flutter Kick|Core|Quads|Bodyweight
    lying-leg-raise|Lying Leg Raise|Core|Quads|Bodyweight
    toe-touch|Toe Touch|Core||Bodyweight
    heel-tap|Heel Tap|Core||Bodyweight
    plank-shoulder-tap|Plank Shoulder Tap|Core|Shoulders,Chest|Bodyweight
    plank-jack|Plank Jack|Core|Shoulders,Cardio|Bodyweight
    bear-plank|Bear Plank|Core|Quads,Shoulders|Bodyweight
    bear-crawl|Bear Crawl|Core|Shoulders,Quads|Bodyweight
    crab-walk|Crab Walk|Triceps|Glutes,Core|Bodyweight
    inchworm|Inchworm|Core|Shoulders,Hamstrings|Bodyweight
    l-sit-hold|L-Sit Hold|Core|Triceps,Quads|Bodyweight
    seated-knee-tuck|Seated Knee Tuck|Core|Quads|Bodyweight
    side-plank-hip-dip|Side Plank Hip Dip|Core|Shoulders,Glutes|Bodyweight
    copenhagen-plank|Copenhagen Plank|Core|Quads,Glutes|Bodyweight
    dragon-flag|Dragon Flag|Core|Lats,Quads|Bodyweight
    burpee|Burpee|Legs|Chest,Shoulders|Bodyweight
    half-burpee|Half Burpee|Core|Legs,Shoulders|Bodyweight
    squat-thrust|Squat Thrust|Core|Legs,Shoulders|Bodyweight
    high-knees|High Knees|Legs|Core,Cardio|Bodyweight
    jumping-jack|Jumping Jack|Legs|Shoulders,Calves|Bodyweight
    skater-hop|Skater Hop|Legs|Glutes,Calves|Bodyweight
    lateral-shuffle|Lateral Shuffle|Legs|Glutes,Calves|Bodyweight
    fast-feet|Fast Feet|Calves|Legs,Cardio|Bodyweight
    sprawl|Sprawl|Legs|Core,Shoulders|Bodyweight
    seal-jack|Seal Jack|Chest|Shoulders,Legs|Bodyweight
    cat-cow-stretch|Cat-Cow Stretch|Mobility|Back,Core|Bodyweight
    arm-circles|Arm Circles|Shoulders|Chest,Upper Back|Bodyweight
    worlds-greatest-stretch|World's Greatest Stretch|Mobility|Hips,Hamstrings|Bodyweight
    leg-swings-stretch|Leg Swings|Mobility|Hips,Hamstrings|Bodyweight
    torso-twist-stretch|Torso Twists|Mobility|Core,Back|Bodyweight
    doorway-chest-stretch|Doorway Chest Stretch|Chest|Shoulders,Mobility|Doorway
    childs-pose|Child's Pose|Back|Shoulders,Hips|Bodyweight
    kneeling-hip-flexor-stretch|Kneeling Hip Flexor Stretch|Hips|Quads,Mobility|Bodyweight
    hamstring-stretch|Hamstring Stretch|Hamstrings|Calves,Mobility|Bodyweight
    standing-quad-stretch|Standing Quad Stretch|Quads|Hips,Mobility|Bodyweight
    seated-forward-fold-stretch|Seated Forward Fold|Hamstrings|Back,Calves|Bodyweight
    cross-body-shoulder-stretch|Cross-Body Shoulder Stretch|Shoulders|Upper Back,Mobility|Bodyweight
    wall-calf-stretch|Wall Calf Stretch|Calves|Mobility|Bodyweight
    butterfly-stretch|Butterfly Stretch|Hips|Groin,Mobility|Bodyweight
    """
    /// slug|mulai|gerak|jaga
    static let petunjuk = """
    machine-chest-press|Duduk rapat ke sandaran, gagang sejajar tengah dada|Dorong ke depan sampai lengan hampir lurus, lalu kembali pelan|Bahu tetap turun dan menempel, siku jangan dikunci
    incline-dumbbell-press|Sandaran miring 30 sampai 45 derajat, dumbbell di samping dada atas|Dorong ke atas sampai lengan hampir lurus, turunkan pelan|Pergelangan lurus, telapak kaki menapak lantai
    seated-dumbbell-press|Duduk tegak, dumbbell setinggi telinga, telapak menghadap depan|Dorong ke atas sampai lengan hampir lurus, turunkan pelan|Perut kencang, pinggang jangan melengkung
    machine-shoulder-press|Duduk rapat ke sandaran, gagang setinggi bahu|Dorong ke atas sampai lengan hampir lurus, turunkan pelan|Bahu jangan terangkat ke telinga
    lateral-raise|Berdiri tegak, dumbbell di samping badan, siku sedikit menekuk|Angkat ke samping sampai setinggi bahu, turunkan pelan|Jangan mengayun badan, pakai beban ringan dulu
    tricep-pushdown|Berdiri dekat kabel, siku menempel di samping badan|Tekan gagang ke bawah sampai lengan lurus, kembali pelan|Hanya lengan bawah yang bergerak
    rope-tricep-pushdown|Berdiri dekat kabel, pegang tali, siku menempel di badan|Tekan ke bawah dan buka ujung tali, kembali pelan|Hanya lengan bawah yang bergerak
    lat-pulldown|Paha terkunci di bantalan, pegang palang lebih lebar dari bahu|Tarik palang ke dada atas dengan siku ke bawah, kembalikan pelan|Dada dibusungkan, jangan mengayun ke belakang
    seated-row|Duduk tegak, lutut sedikit menekuk, lengan lurus ke depan|Tarik gagang ke perut sambil merapatkan tulang belikat, kembali pelan|Punggung lurus, badan jangan ikut mengayun
    chest-supported-row|Dada menempel di bantalan, lengan lurus ke bawah|Tarik beban ke arah pinggang, rapatkan tulang belikat, turunkan pelan|Dada jangan terangkat dari bantalan
    machine-row|Dada menempel di bantalan, lengan lurus ke depan|Tarik gagang ke samping perut, rapatkan tulang belikat, kembali pelan|Bahu tetap turun
    face-pull|Kabel setinggi wajah, pegang tali, mundur selangkah|Tarik tali ke arah wajah dengan siku terbuka, kembali pelan|Beban ringan, rasakan di bahu belakang
    bicep-curl|Berdiri tegak, dumbbell di samping badan|Tekuk siku sampai dumbbell mendekati bahu, turunkan pelan|Siku diam di samping badan, jangan mengayun
    hammer-curl|Berdiri tegak, telapak tangan saling berhadapan|Tekuk siku tanpa memutar tangan, turunkan pelan|Siku diam di samping badan
    leg-press|Punggung dan pinggul rapat ke sandaran, kaki selebar bahu|Turunkan sampai lutut sekitar 90 derajat, dorong lewat tumit|Pinggul jangan terangkat, lutut jangan dikunci
    goblet-squat|Pegang satu dumbbell di depan dada, kaki selebar bahu|Turunkan pinggul seperti duduk, dorong lantai untuk berdiri|Dada tegak, lutut searah jari kaki
    dumbbell-romanian-deadlift|Berdiri, dumbbell di depan paha, lutut sedikit menekuk|Dorong pinggul ke belakang sampai paha belakang terasa tertarik, lalu berdiri|Punggung selalu lurus, dumbbell dekat dengan kaki
    romanian-deadlift|Berdiri, barbel di depan paha, lutut sedikit menekuk|Dorong pinggul ke belakang sampai paha belakang tertarik, lalu berdiri|Punggung selalu lurus, barbel dekat dengan kaki
    leg-curl|Tengkurap, bantalan di atas tumit, pinggul menempel|Tekuk lutut sampai tumit mendekati bokong, turunkan pelan|Pinggul jangan terangkat
    lying-leg-curl|Tengkurap, bantalan di atas tumit, pinggul menempel|Tekuk lutut sampai tumit mendekati bokong, turunkan pelan|Pinggul jangan terangkat
    seated-leg-curl|Duduk rapat, bantalan di belakang pergelangan kaki|Tekuk lutut ke bawah sejauh yang nyaman, kembali pelan|Punggung tetap menempel di sandaran
    leg-extension|Duduk rapat, bantalan di atas punggung kaki|Luruskan lutut, tahan sebentar, turunkan pelan|Jangan menendang, gerakannya terkendali
    calf-raise|Berdiri dengan ujung kaki, tumit bebas turun|Naik setinggi mungkin, tahan sebentar, turunkan pelan|Lutut lurus tapi tidak dikunci
    standing-calf-raise|Berdiri dengan ujung kaki, tumit bebas turun|Naik setinggi mungkin, tahan sebentar, turunkan pelan|Lutut lurus tapi tidak dikunci
    seated-calf-raise|Duduk, ujung kaki di pijakan, beban di atas paha|Angkat tumit setinggi mungkin, turunkan pelan|Rasakan regangan di bawah sebelum naik lagi
    split-squat|Satu kaki di depan, satu di belakang, badan tegak|Turunkan lutut belakang mendekati lantai, dorong lewat tumit depan|Lutut depan searah jari kaki. Ganti kaki
    step-up|Satu kaki penuh di atas bangku|Naik dengan mendorong tumit atas, turun pelan|Jangan menolak dengan kaki bawah. Ganti kaki
    hip-thrust|Punggung atas di bangku, beban di lipatan pinggul|Angkat pinggul sampai lurus dengan badan, tahan, turunkan|Dagu ditarik, pinggang jangan melengkung
    dead-bug|Telentang, lengan ke atas, lutut 90 derajat|Luruskan tangan dan kaki yang berlawanan, kembali, ganti sisi|Pinggang selalu menempel di lantai
    plank|Siku di bawah bahu, badan lurus dari kepala ke tumit|Tahan posisinya sambil tetap bernapas|Pinggul jangan turun atau naik
    running|Badan tegak, pandangan ke depan, bahu rileks|Langkah pendek dan ringan, lengan mengayun santai|Santai saja, masih bisa sambil ngobrol
    walking|Badan tegak, pandangan ke depan|Langkah santai dengan lengan mengayun|Napas tetap ringan
    treadmill-incline-walk|Badan tegak, jangan bergantung di pegangan|Jalan dengan langkah tetap di tanjakan|Turunkan kemiringan kalau pinggang tidak nyaman
    bench-press|Telentang, kaki menapak, pegang barbel sedikit lebih lebar dari bahu|Turunkan ke tengah dada, dorong sampai lengan lurus|Tulang belikat dirapatkan. Minta teman menjaga kalau berat
    dumbbell-bench-press|Telentang, dumbbell di samping dada, kaki menapak|Dorong ke atas sampai lengan hampir lurus, turunkan pelan|Tulang belikat dirapatkan, pergelangan lurus
    incline-bench-press|Sandaran miring 30 sampai 45 derajat, barbel di atas dada|Turunkan ke dada atas, dorong sampai lengan lurus|Kaki menapak, bahu tetap turun
    squat|Barbel di punggung atas, kaki selebar bahu|Turunkan pinggul sampai paha kira-kira sejajar lantai, lalu berdiri|Dada tegak, lutut searah jari kaki
    bodyweight-squat|Berdiri, kaki selebar bahu|Turunkan pinggul seperti duduk, lalu berdiri|Dada tegak, lutut searah jari kaki
    barbell-row|Badan condong dari pinggul, punggung lurus|Tarik barbel ke perut, rapatkan tulang belikat, turunkan pelan|Badan jangan ikut naik turun
    dumbbell-bent-over-row|Badan condong dari pinggul, punggung lurus|Tarik dumbbell ke arah pinggang, turunkan pelan|Badan jangan ikut naik turun
    one-arm-dumbbell-row|Satu tangan dan lutut di bangku, punggung lurus|Tarik dumbbell ke arah pinggang, turunkan pelan|Bahu jangan memutar. Ganti sisi
    overhead-press|Berdiri, barbel di depan bahu|Dorong lurus ke atas kepala, turunkan pelan|Perut dan bokong kencang, pinggang jangan melengkung
    deadlift|Barbel di atas tengah kaki, punggung lurus|Dorong lantai dan berdiri, lalu turunkan lewat pinggul|Barbel dekat dengan kaki, punggung jangan membungkuk
    forward-lunge|Berdiri tegak, kaki selebar pinggul|Langkah ke depan, turunkan lutut belakang, dorong kembali|Badan tegak. Ganti kaki
    walking-lunge|Berdiri tegak, dumbbell di samping badan|Melangkah sambil menurunkan lutut belakang, lanjut kaki lain|Badan tegak, langkah terkendali
    bulgarian-split-squat|Kaki belakang di atas bangku, badan tegak|Turunkan badan lewat kaki depan, dorong tumit untuk naik|Lutut depan searah jari kaki. Ganti kaki
    crunch|Telentang, lutut ditekuk, tangan di samping kepala|Angkat bahu dari lantai, turunkan pelan|Jangan menarik leher
    lying-leg-raise|Telentang, kaki lurus, tangan di samping badan|Angkat kaki, turunkan pelan sebelum menyentuh lantai|Pinggang menempel di lantai
    hanging-leg-raise|Bergantung di palang, bahu aktif|Angkat kaki ke depan, turunkan pelan|Jangan mengayun
    russian-twist|Duduk condong ke belakang, perut kencang|Putar badan ke kiri dan kanan bergantian|Punggung lurus, yang berputar badannya
    mountain-climber|Posisi push-up, badan lurus|Tarik lutut ke dada bergantian|Pinggul tetap rendah dan stabil
    burpee|Berdiri, kaki selebar bahu|Jongkok, lempar kaki ke posisi push-up, kembali, lalu lompat|Mendarat lembut. Pelan dulu kalau baru mulai
    jump-squat|Berdiri, kaki selebar bahu|Turun squat, lompat, mendarat dengan lutut menekuk|Mendarat lembut
    push-up|Tangan sedikit lebih lebar dari bahu, badan lurus|Turunkan dada mendekati lantai, dorong ke atas|Pinggul jangan turun
    knee-push-up|Lutut di lantai, badan lurus dari kepala ke lutut|Turunkan dada mendekati lantai, dorong ke atas|Pinggul jangan tertinggal
    high-knees|Berdiri tegak|Lari di tempat dengan lutut setinggi pinggul|Mendarat di ujung kaki
    pull-up|Bergantung, tangan sedikit lebih lebar dari bahu|Tarik badan sampai dagu melewati palang, turun pelan|Jangan mengayun
    chin-up|Bergantung, telapak menghadap badan|Tarik badan sampai dagu melewati palang, turun pelan|Jangan mengayun
    assisted-pull-up|Lutut di bantalan, pegang palang|Tarik badan sampai dagu melewati palang, turun pelan|Bahu turun sebelum menarik
    glute-bridge|Telentang, lutut ditekuk, kaki menapak|Angkat pinggul sampai lurus, tahan, turunkan|Dorong lewat tumit
    pec-deck|Duduk rapat, siku sedikit menekuk|Rapatkan kedua lengan di depan dada, buka pelan|Bahu tetap turun
    cable-fly|Berdiri di antara kabel, siku sedikit menekuk|Rapatkan tangan di depan dada, buka pelan|Sudut siku tidak berubah
    dumbbell-fly|Telentang, dumbbell di atas dada, siku sedikit menekuk|Buka lengan ke samping, rapatkan kembali|Turun hanya sejauh yang nyaman di bahu
    rear-delt-fly|Badan condong, punggung lurus, dumbbell di bawah|Buka lengan ke samping, turunkan pelan|Beban ringan, jangan mengayun
    front-raise|Berdiri tegak, dumbbell di depan paha|Angkat ke depan sampai setinggi bahu, turunkan pelan|Jangan mengayun badan
    shrug|Berdiri tegak, beban di samping badan|Angkat bahu ke arah telinga, tahan, turunkan pelan|Bahu naik turun saja, jangan diputar
    tricep-kickback|Badan condong, siku di samping badan|Luruskan lengan ke belakang, kembali pelan|Lengan atas tidak bergerak
    dumbbell-overhead-tricep-extension|Dumbbell di atas kepala dengan dua tangan|Tekuk siku ke belakang kepala, luruskan lagi|Siku tetap mengarah ke depan
    skull-crusher|Telentang, beban di atas dada, lengan lurus|Tekuk siku ke arah dahi, luruskan lagi|Lengan atas diam, pakai beban ringan dulu
    hip-abduction-machine|Duduk rapat, bantalan di luar lutut|Buka kaki ke samping, kembali pelan|Punggung menempel di sandaran
    hip-adduction-machine|Duduk rapat, bantalan di dalam lutut|Rapatkan kaki, kembali pelan|Mulai dari bukaan yang nyaman
    back-extension|Pinggul di bantalan, badan lurus|Turunkan badan dari pinggul, naik sampai lurus|Jangan melengkung ke belakang
    side-plank|Bertumpu di satu siku, badan lurus menyamping|Tahan pinggul tetap terangkat|Jangan lupa bernapas. Ganti sisi
    bird-dog|Merangkak, punggung datar|Luruskan tangan dan kaki yang berlawanan, kembali, ganti sisi|Pinggul tidak miring
    """
}
