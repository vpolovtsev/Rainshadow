"""Replay Rainshadow's built-in inspection in a hidden Windows host, never on the primary display."""
# [FICTIONAL] Inspection presets exercise invented game scenarios.
import argparse
from datetime import datetime
import os
from pathlib import Path
import re
import subprocess
import time

import win32api as api
import win32con as win
import win32event as events
import win32gui as gui
import win32process as process

ROOT = Path(__file__).resolve().parents[1]
# Name -> width, height, fixed simulation Hz (0 = real time), in-player switches.
SCENES = {
    'layer-plumes': (3840, 2160, 0, '--plumes --time-plumes --layer-probe'),
    'native-plumes': (3840, 2160, 0, '--plumes --time-plumes'),
    'cinders': (1280, 720, 30, '--plumes --cinders --brief-cinders'),
    'cinders-1080': (1920, 1080, 30, '--plumes --cinders'),
    'cinders-2160': (3840, 2160, 30, '--plumes --cinders'),
    'cinders-mix': (1280, 720, 30, '--plumes --cinders --motion --record-mix'),
    'cinders-film': (1920, 1080, 30, '--plumes --cinders --motion --record-mix'),
    'plumes': (1280, 720, 30, '--plumes --short'),
    'plumes-1080': (1920, 1080, 30, '--plumes'),
    'plumes-block-2160': (3840, 2160, 30, '--plumes --short'),
    'plumes-2160': (3840, 2160, 30, '--plumes'),
    'plumes-film': (1920, 1080, 30, '--plumes --motion'),
    'trace-impact': (3840, 2160, 0, '--tyres --time-tyres --trace-impact'),
    'trace-impact-720': (1280, 720, 0, '--tyres --time-tyres --trace-impact'),
    'native-tyres': (3840, 2160, 0, '--tyres --time-tyres'),
    'tyres': (1280, 720, 30, '--tyres --short'),
    'shoes-1080': (1920, 1080, 30, '--tyres --shoes'),
    'shoes-2160': (3840, 2160, 30, '--tyres --shoes'),
    'tyres-1080': (1920, 1080, 30, '--tyres'),
    'tyres-2160': (3840, 2160, 30, '--tyres'),
    'tyres-film': (1920, 1080, 30, '--tyres --motion'),
    'sampling': (1280, 720, 30, '--sampling --short'),
    'sampling-1080': (1920, 1080, 30, '--sampling'),
    'sampling-2160': (3840, 2160, 30, '--sampling'),
    'fracture': (1280, 720, 30, '--fracture --short'),
    'fracture-1080': (1920, 1080, 30, '--fracture'),
    'fracture-2160': (3840, 2160, 30, '--fracture'),
    'fracture-debris': (1920, 1080, 30, '--fracture --fracture-load --short'),
    'fracture-load': (1920, 1080, 30, '--fracture --fracture-load'),
    'fracture-film': (1920, 1080, 30, '--fracture --motion --record-mix'),
    'startle': (1280, 720, 30, '--startle --short'),
    'startle-1080': (1920, 1080, 30, '--startle'),
    'startle-2160': (3840, 2160, 30, '--startle'),
    'startle-film': (1920, 1080, 30, '--startle --motion'),
    'winter': (1280, 720, 30, '--winter --short'),
    'winter-1080': (1920, 1080, 30, '--winter'),
    'winter-2160': (3840, 2160, 30, '--winter'),
    'winter-film': (1920, 1080, 30, '--winter --motion --record-mix'),
    'yards': (1280, 720, 30, '--yards --short'),
    'yards-1080': (1920, 1080, 30, '--yards'),
    'yards-2160': (3840, 2160, 30, '--yards'),
    'yards-film': (1920, 1080, 30, '--yards --motion'),
    'skyline': (1280, 720, 30, '--skyline --short'),
    'skyline-1080': (1920, 1080, 30, '--skyline'),
    'skyline-2160': (3840, 2160, 30, '--skyline'),
    'skyline-film': (1920, 1080, 30, '--skyline --motion'),
    'parked': (1920, 1080, 30, '--parked'),
    'parked-film': (1920, 1080, 30, '--parked --motion'),
    'parked-2160': (3840, 2160, 30, '--parked'),
    'costume': (1280, 720, 30, '--stride --costume --short'),
    'costume-1080': (1920, 1080, 30, '--stride --costume'),
    'costume-2160': (3840, 2160, 30, '--stride --costume'),
    'costume-film': (1920, 1080, 30, '--stride --costume --motion'),
    'bogies': (1920, 1080, 30, '--stride --fleet --running-gear'),
    'burst': (1920, 1080, 30, '--stride --fleet --burst --brief'),
    'fleet': (1280, 720, 30, '--stride --fleet --short'),
    'fleet-1080': (1920, 1080, 30, '--stride --fleet --brief'),
    'roll': (1280, 720, 30, '--rollover'),
    'roll-1080': (1920, 1080, 30, '--rollover'),
    'roll-film': (1920, 1080, 30, '--rollover --motion --record-mix'),
    'roll-2160': (3840, 2160, 30, '--rollover'),
    'fleet-film': (1920, 1080, 30, '--stride --fleet --motion --record-mix'),
    'fleet-2160': (3840, 2160, 30, '--stride --fleet'),
    'loss-1080': (1920, 1080, 30, '--stride --fleet --loss'),
    'loss-2160': (3840, 2160, 30, '--stride --fleet --loss'),
    'loss-film': (1920, 1080, 30, '--stride --fleet --loss --motion --record-mix'),
    'links-1080': (1920, 1080, 30, '--stride --fleet --links'),
    'links-2160': (3840, 2160, 30, '--stride --fleet --links'),
    'links-film': (1920, 1080, 30, '--stride --fleet --links --motion --record-mix'),
    'porters': (1920, 1080, 30, '--stride --porters'),
    'porters-2160': (3840, 2160, 30, '--stride --porters --all'),
    'porters-angles': (1280, 720, 30, '--stride --porters --study-seams'),
    'porters-pair': (3840, 2160, 30, '--stride --porters --pair'),
    'porters-film': (1920, 1080, 30, '--stride --porters --motion --record-mix'),
    'airfield': (1920, 1080, 30, '--airfield'),
    'airfield-2160': (3840, 2160, 30, '--airfield'),
    'arrivals-film': (1920, 1080, 30, '--stride --arrivals --motion --record-mix'),
    'arrivals': (1920, 1080, 30, '--stride --arrivals'),
    'arrivals-all': (1920, 1080, 30, '--stride --arrivals --all'),
    'arrivals-2160': (3840, 2160, 30, '--stride --arrivals --all'),
    'falls-plan': (1600, 900, 30, '--stride --groundfall --motion --montage'),
    'falls-film': (1920, 1080, 30, '--stride --groundfall --motion --record-mix'),
    'deployments': (1280, 720, 30, '--stride --deployments'),
    'wakes-timing': (3840, 2160, 0, '--stride --wakes --cost-wake'),
    'wakes-traffic': (3840, 2160, 0, '--stride --wakes --cost-wake --convoy'),
    'wakes-ultra': (3840, 2160, 0, '--stride --wakes --cost-wake --cinematic'),
    'wakes-convoy': (1920, 1080, 30, '--stride --wakes --convoy'),
    'wakes-convoy-2160': (3840, 2160, 30, '--stride --wakes --convoy'),
    'wakes-convoy-film': (1920, 1080, 30, '--stride --wakes --convoy --motion --record-mix'),
    'wakes': (1920, 1080, 30, '--stride --wakes'),
    'whiteout': (1920, 1080, 30, '--stride --whiteout'),
    'whiteout-night': (1920, 1080, 30, '--stride --whiteout --night-screen'),
    'whiteout-2160': (3840, 2160, 30, '--stride --whiteout'),
    'whiteout-night-2160': (3840, 2160, 30, '--stride --whiteout --night-screen'),
    'whiteout-timing': (3840, 2160, 0, '--stride --whiteout --cost-screen'),
    'whiteout-line': (3840, 2160, 0, '--stride --whiteout --cost-screen --line-screen'),
    'whiteout-line-film': (1920, 1080, 30, '--stride --whiteout --line-screen --motion --record-mix'),
    'whiteout-ultra': (3840, 2160, 0, '--stride --whiteout --cost-screen --cinematic'),
    'whiteout-film': (1920, 1080, 30, '--stride --whiteout --motion --record-mix'),
    'whiteout-night-film': (1920, 1080, 30, '--stride --whiteout --night-screen --motion --record-mix'),
    'wakes-2160': (3840, 2160, 30, '--stride --wakes'),
    'wakes-film': (1920, 1080, 30, '--stride --wakes --motion --record-mix'),
    'wakes-cold': (1920, 1080, 30, '--stride --wakes --frost'),
    'wakes-cold-2160': (3840, 2160, 30, '--stride --wakes --frost'),
    'wakes-cold-film': (1920, 1080, 30, '--stride --wakes --frost --motion --record-mix'),
    'wakes-wet': (1920, 1080, 30, '--stride --wakes --wet'),
    'wakes-wet-2160': (3840, 2160, 30, '--stride --wakes --wet'),
    'wakes-wet-film': (1920, 1080, 30, '--stride --wakes --wet --motion --record-mix'),
    'wakes-repeat': (1920, 1080, 30, '--stride --wakes --compaction'),
    'wakes-repeat-2160': (3840, 2160, 30, '--stride --wakes --compaction'),
    'wakes-repeat-cold': (1920, 1080, 30, '--stride --wakes --frost --compaction'),
    'wakes-repeat-cold-2160': (3840, 2160, 30, '--stride --wakes --frost --compaction'),
    'wakes-city': (1920, 1080, 30, '--stride --wakes --asphalt'),
    'wakes-city-2160': (3840, 2160, 30, '--stride --wakes --asphalt'),
    'wakes-rotor': (1920, 1080, 30, '--stride --wakes --lift'),
    'wakes-rotor-2160': (3840, 2160, 30, '--stride --wakes --lift'),
    'wakes-rotor-film': (1920, 1080, 30, '--stride --wakes --lift --motion --record-mix'),
    'shot-dust': (1920, 1080, 30, '--stride --shot-dust'),
    'shot-dust-2160': (3840, 2160, 30, '--stride --shot-dust'),
    'shot-dust-cold': (1920, 1080, 30, '--stride --shot-dust --frost'),
    'shot-dust-cold-2160': (3840, 2160, 30, '--stride --shot-dust --frost'),
    'shot-dust-wet': (1920, 1080, 30, '--stride --shot-dust --wet'),
    'shot-dust-wet-2160': (3840, 2160, 30, '--stride --shot-dust --wet'),
    'shot-dust-film': (1920, 1080, 30, '--stride --shot-dust --motion --record-mix'),
    'exhaust': (1920, 1080, 30, '--stride --exhaust'),
    'exhaust-2160': (3840, 2160, 30, '--stride --exhaust'),
    'exhaust-frost': (1920, 1080, 30, '--stride --exhaust --frost'),
    'exhaust-frost-2160': (3840, 2160, 30, '--stride --exhaust --frost'),
    'exhaust-timing': (3840, 2160, 0, '--stride --exhaust --time-exhaust'),
    'exhaust-ultra': (3840, 2160, 0, '--stride --exhaust --time-exhaust --cinematic'),
    'exhaust-film': (1920, 1080, 30, '--stride --exhaust --motion --record-mix'),
    'exhaust-frost-film': (1920, 1080, 30, '--stride --exhaust --motion --record-mix --frost'),
    'motors': (1920, 1080, 30, '--stride --motors'),
    'motors-2160': (3840, 2160, 30, '--stride --motors'),
    'motors-cold': (1920, 1080, 30, '--stride --motors --frost'),
    'motors-cold-2160': (3840, 2160, 30, '--stride --motors --frost'),
    'motors-film': (1920, 1080, 30, '--stride --motors --motion --record-mix'),
    'motors-winter': (1920, 1080, 30, '--stride --motors --frost --motion --record-mix'),
    'smoke-film': (1920, 1080, 30, '--stride --screen --motion --record-mix'),
    'smoke': (1920, 1080, 30, '--stride --screen'),
    'smoke-2160': (3840, 2160, 30, '--stride --screen'),
    'discovery': (1920, 1080, 30, '--stride --discovery'),
    'discovery-2160': (3840, 2160, 30, '--stride --discovery'),
    'boundaries': (1920, 1080, 30, '--stride --field-cover'),
    'boundaries-2160': (3840, 2160, 30, '--stride --field-cover'),
    'boundaries-film': (1920, 1080, 30, '--stride --field-cover --motion --record-mix'),
    'boundary-cards': (1920, 1080, 30, '--stride --field-cover --field-cards'),
    'trenches-film': (1920, 1080, 30, '--stride --trenches --motion --record-mix'),
    'trenches': (1920, 1080, 30, '--stride --trenches'),
    'trenches-2160': (3840, 2160, 30, '--stride --trenches'),
    'spaceport': (1920, 1080, 30, '--stride --spaceport'),
    'spaceport-film': (1920, 1080, 30, '--stride --spaceport --motion --record-mix'),
    'spaceport-2160': (3840, 2160, 30, '--stride --spaceport'),
    'firing-line': (1920, 1080, 30, '--stride --firing-line'),
    'firing-line-2160': (3840, 2160, 30, '--stride --firing-line'),
    'reports-plan': (1280, 720, 30, '--stride --reports --motion --montage'),
    'reports-film': (1920, 1080, 30, '--stride --reports --motion --record-mix'),
    'reports': (1920, 1080, 30, '--stride --reports'),
    'reports-2160': (3840, 2160, 30, '--stride --reports'),
    'falls': (1600, 900, 30, '--stride --groundfall'),
    'falls-field': (1920, 1080, 30, '--stride --groundfall --sandbox-floor'),
    'falls-field-2160': (3840, 2160, 30, '--stride --groundfall --sandbox-floor'),
    'falls-all': (1920, 1080, 30, '--stride --groundfall --all'),
    'falls-2160': (3840, 2160, 30, '--stride --groundfall --all'),
    'jets-film': (1920, 1080, 30, '--stride --jets --motion --record-mix'),
    'jets-plan': (1600, 900, 30, '--stride --jets --motion --montage'),
    'jets-bank': (1920, 1080, 30, '--stride --jets --seats --bank'),
    'jets-pass': (1920, 1080, 30, '--stride --jets --pass'),
    'jets-crossing': (3840, 2160, 30, '--stride --jets --pass'),
    'jets-seats': (1920, 1080, 30, '--stride --jets --seats'),
    'jets-cabin': (3840, 2160, 30, '--stride --jets --seats'),
    'jets-pairs': (3840, 2160, 30, '--stride --jets --pairs'),
    'jets-small': (1920, 1080, 30, '--stride --jets --pairs'),
    'rotors-film': (1920, 1080, 30, '--stride --rotors --motion --record-mix'),
    'rotors-plan': (1600, 900, 30, '--stride --rotors --motion --montage'),
    'rotors-lift': (1920, 1080, 30, '--stride --rotors --lift'),
    'rotors-rise': (3840, 2160, 30, '--stride --rotors --lift'),
    'rotors-seats': (1920, 1080, 30, '--stride --rotors --seats'),
    'rotors-cabin': (3840, 2160, 30, '--stride --rotors --seats'),
    'rotors-pair': (3840, 2160, 30, '--stride --rotors --pair'),
    'rotors-small': (1920, 1080, 30, '--stride --rotors --pair'),
    'patrols-pair': (3840, 2160, 30, '--stride --patrols --pair'),
    'patrols-2160': (3840, 2160, 30, '--stride --patrols --all'),
    'patrols-film': (1920, 1080, 30, '--stride --patrols --motion --record-mix'),
    'patrols-cabins': (1920, 1080, 30, '--stride --patrols --cabins'),
    'patrols-detail': (1920, 1080, 30, '--stride --patrols --detail'),
    'carriers-2160': (3840, 2160, 30, '--stride --carriers --all'),
    'carriers-film': (1920, 1080, 30, '--stride --carriers --motion --record-mix'),
    'carriers-spent': (1920, 1080, 30, '--stride --carriers --spent'),
    'carriers-cabins': (1920, 1080, 30, '--stride --carriers --cabins'),
    'carriers-detail': (1920, 1080, 30, '--stride --carriers --carriage'),
    'carriers-light': (1920, 1080, 30, '--stride --carriers'),
    'carriers-pair': (3840, 2160, 30, '--stride --carriers --pair'),
    'guns': (1280, 720, 30, '--stride --fleet --guns --short'),
    'guns-1080': (1920, 1080, 30, '--stride --fleet --guns --brief'),
    'guns-fire': (1920, 1080, 30, '--stride --fleet --guns --burst --brief'),
    'guns-film': (1920, 1080, 30, '--stride --fleet --guns --motion --record-mix'),
    'guns-2160': (3840, 2160, 30, '--stride --fleet --guns'),
    'patrol-report': (1920, 1080, 30, '--patrol-report'),
    'patrol-report-2160': (3840, 2160, 30, '--patrol-report'),
    'road-report': (1920, 1080, 30, '--road-report'),
    'road-report-2160': (3840, 2160, 30, '--road-report'),
    'foot-report': (1280, 720, 30, '--foot-report'),
    'foot-report-1080': (1920, 1080, 30, '--foot-report'),
    'foot-report-2160': (3840, 2160, 30, '--foot-report'),
    'foot-film': (1920, 1080, 30, '--foot-report --motion --record-mix'),
    'posture': (1280, 720, 30, '--stride --low-walk'),
    'posture-1080': (1920, 1080, 30, '--stride --low-walk'),
    'posture-2160': (3840, 2160, 30, '--stride --low-walk'),
    'posture-film': (1920, 1080, 30, '--stride --low-walk --motion --record-mix'),
    'drill': (1280, 720, 30, '--stride --drill'),
    'drill-1080': (1920, 1080, 30, '--stride --drill'),
    'drill-2160': (3840, 2160, 30, '--stride --drill'),
    'drill-film': (1920, 1080, 30, '--stride --drill --motion'),
    'stride': (1920, 1080, 30, '--stride'),
    'packs': (1280, 720, 30, '--stride --packs'),
    'packs-2160': (3840, 2160, 30, '--stride --packs'),
    'packs-film': (1920, 1080, 30, '--stride --packs --motion'),
    'fittings': (1280, 720, 30, '--stride --fittings'),
    'fittings-2160': (3840, 2160, 30, '--stride --fittings'),
    'fittings-film': (1920, 1080, 30, '--stride --fittings --motion'),
    'faces': (1280, 720, 30, '--stride --faces'),
    'faces-2160': (3840, 2160, 30, '--stride --faces'),
    'faces-film': (1920, 1080, 30, '--stride --faces --motion'),
    'stride-2160': (3840, 2160, 30, '--stride'),
    'stride-film': (1920, 1080, 30, '--stride --motion'),
    'districts': (1920, 1080, 30, '--districts'),
    'districts-2160': (3840, 2160, 30, '--districts'),
    'bays': (1920, 1080, 30, '--bays'),
    'bays-2160': (3840, 2160, 30, '--bays'),
    'bays-light': (1920, 1080, 30, '--bays --bays-light'),
    'meadow': (1920, 1080, 30, '--meadow'),
    'meadow-2160': (3840, 2160, 30, '--meadow'),
    'deposits': (1920, 1080, 30, '--bays --deposits'),
    'deposits-2160': (3840, 2160, 30, '--bays --deposits'),
    'bays-film': (1920, 1080, 30, '--bays --motion'),
    'scrap': (1920, 1080, 30, '--scrap'),
    'scrap-2160': (3840, 2160, 30, '--scrap'),
    'scrap-film': (1920, 1080, 30, '--scrap --motion'),
    'corners': (1280, 720, 30, '--corners'),
    'corners-film': (1920, 1080, 30, '--corners --motion'),
    'corners-2160': (3840, 2160, 30, '--corners'),
    'streets': (1280, 720, 30, '--streets'),
    'streets-2160': (3840, 2160, 30, '--streets'),
    'streets-film': (1920, 1080, 30, '--streets --motion'),
    'scenery': (1280, 720, 30, '--scenery'),
    'scenery-1080': (1920, 1080, 30, '--scenery'),
    'scenery-2160': (3840, 2160, 30, '--scenery'),
    'scenery-art': (1280, 720, 30, '--scenery-art'),
    'frames': (1280, 720, 30, '--frames'),
    'frames-1080': (1920, 1080, 30, '--frames'),
    'frames-2160': (3840, 2160, 30, '--frames'),
    'sandbox': (1280, 720, 30, '--sandbox'),
    'sandbox-2160': (3840, 2160, 30, '--sandbox'),
    'tailoring': (1920, 1080, 30, '--tailoring'),
    'tailoring-2160': (3840, 2160, 30, '--tailoring'),
    'lenses': (1920, 1080, 30, '--lenses'),
    'lenses-2160': (3840, 2160, 30, '--lenses'),
    'joiners': (1920, 1080, 30, '--joiners'),
    'joiners-2160': (3840, 2160, 30, '--joiners'),
    'joiners-film': (1920, 1080, 30, '--joiners --motion'),
    'workshops': (1920, 1080, 30, '--workshops'),
    'station': (1920, 1080, 30, '--station'),
    'station-hd': (1280, 720, 30, '--station'),
    'station-2160': (3840, 2160, 30, '--station'),
    'station-wide': (3440, 1440, 30, '--station'),
    'desk': (1920, 1080, 30, '--desk'),
    'desk-hd': (1280, 720, 30, '--desk --boreal'),
    'desk-wide': (3440, 1440, 30, '--desk --caspian'),
    'desk-woods': (2560, 1440, 30, '--desk --cedar'),
    'desk-ten': (1280, 720, 30, '--desk --stress'),
    'desk-city': (1920, 1080, 30, '--desk --city'),
    'desk-2160': (3840, 2160, 30, '--desk'),
    'operations': (1920, 1080, 30, '--operations'),
    'catalogue': (1280, 720, 30, '--roster --catalogue'),
    'bankfall': (1920, 1080, 30, '--bankfall'),
    'bankfall-film': (1920, 1080, 30, '--bankfall --motion'),
    'bankfall-2160': (3840, 2160, 30, '--bankfall'),
    'soil': (3840, 2160, 0, '--soil'),
    'soil-fast': (3840, 2160, 0, '--soil --fast'),
    'soil-full': (3840, 2160, 0, '--soil --cinematic'),
    'damage': (1920, 1080, 30, '--damage'),
    'damage-motion': (1920, 1080, 30, '--damage --motion'),
    'trace-crowd': (3840, 2160, 0, '--performance --crowd --trace-live'),
    'trace-edges': (3840, 2160, 0, '--performance --crowd --trace-live --edges'),
    'trace-fast': (3840, 2160, 0, '--performance --crowd --trace-live --fast'),
    'trace-follow': (3840, 2160, 0, '--performance --follow --trace-live'),
    'crowd': (3840, 2160, 0, '--performance --crowd'),
    'gloss': (1920, 1080, 30, '--gloss'),
    'gloss-2160': (3840, 2160, 30, '--gloss'),
    'light-720': (1280, 720, 30, '--lighting'),
    'light-2160': (3840, 2160, 30, '--lighting'),
    'native-edges': (3840, 2160, 0, '--performance --follow --edges'),
    'native-fidelity': (3840, 2160, 0, '--performance --follow --fidelity'),
    'native-rt': (3840, 2160, 0, '--performance --follow'),
    'native-yards': (3840, 2160, 0, '--yards --time-yards'),
    'native-cuts': (3840, 2160, 0, '--corners --time-cuts'),
    'native-cuts-script': (3840, 2160, 0, '--corners --time-cuts --script-ground'),
    'corners-script-2160': (3840, 2160, 30, '--corners --script-ground'),
    'native-city': (3840, 2160, 0, '--performance --city --follow'),
    'native-city-hybrid': (3840, 2160, 0, '--performance --city --hybrid --follow'),
    'native-classic': (3840, 2160, 0, '--performance --raster --follow'),
    'native-fast': (3840, 2160, 0, '--performance --fast --follow'),
    'native-full': (3840, 2160, 0, '--performance --full --follow'),
    'native-hybrid': (3840, 2160, 0, '--performance --hybrid --follow'),
    'native-cinema-edges': (3840, 2160, 0, '--performance --cinematic --hybrid --full --follow --edges'),
    'native-cinema-fidelity': (3840, 2160, 0, '--performance --cinematic --hybrid --full --follow --fidelity'),
    'native-cinema': (3840, 2160, 0, '--performance --cinematic --hybrid --full --follow'),
    'native-ten': (3840, 2160, 0, '--performance --stress'),
    'release': (1920, 1080, 30, '--roster --motion'),
    'final-places': (1440, 810, 30, '--landscapes'),
    'final-weather': (1600, 900, 30, '--stress'),
    'final-air': (1600, 900, 30, '--air'),
    'final-match': (1280, 720, 10, '--outcome'),
}


def read_trace(dest, returncode):
    # An early startup failure may only write the engine log. Report
    # that error before attempting to read a missing game transcript.
    for filename in ['engine.log', 'console.out']:
        path = dest / filename
        if not path.is_file():
            continue
        output = path.read_text(encoding='utf-8', errors='replace')
        if 'alloc_static' in output or 'out of memory' in output.lower():
            raise SystemExit(f'Allocation failed in {filename} (exit {returncode}). Check {dest} and memory.txt.')
        error = re.search(r'(?im)^.*(?:ERROR:|WARNING:|failed to|Invalid call|Parser Error|crashed).*$', output)
        if error:
            raise SystemExit(f'{filename}: {error.group(0)} ({dest})')
    if not (dest / 'run.txt').is_file():
        raise SystemExit(f'Player exited with {returncode} before the inspection started. See {dest}')
    trace = (dest / 'run.txt').read_text(encoding='utf-8')
    for line in trace.splitlines():
        if any(t in line for t in ('Native (', 'Ray queries', 'Frame intervals', 'PLUME ', 'Layers ', 'FAIL', 'END failures')):
            print(line)
    if returncode or not trace.rstrip().endswith('END failures=0'):
        raise SystemExit(f'Player inspection failed (exit {returncode}). See {dest}')


def replay(scene, name, source=False, reserve_mb=0, timeout=None):
    w, h, hz, switches = SCENES[scene]
    if scene=='scenery-art' and not source:
        raise SystemExit('Use --source for the scenery authoring pass.')
    rect = next((m[2] for m in api.EnumDisplayMonitors()
                 if not api.GetMonitorInfo(m[0])['Flags'] & win.MONITORINFOF_PRIMARY
                 and m[2][2]-m[2][0] >= w and m[2][3]-m[2][1] >= h), None)
    if rect is None:
        raise SystemExit('No secondary display of sufficient size. No game launched.')
    x, y = rect[:2]
    player = ROOT / 'player'
    if not source and not all((player / ('Rainshadow.' + ext)).is_file() for ext in ('exe', 'pck')):
        raise SystemExit('Build.cmd is required first.')
    work = ROOT / '.work'
    profile = work / 'profile'
    profile.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, TEMP=str(work), TMP=str(work), APPDATA=str(profile), LOCALAPPDATA=str(profile))
    dest = ROOT / 'captures' / name
    dest.mkdir(parents=True, exist_ok=False)
    print(dest, flush=True)
    host = gui.CreateWindowEx(win.WS_EX_TOOLWINDOW | win.WS_EX_NOACTIVATE, 'Static',
                              'Rainshadow offscreen check', win.WS_POPUP, x, y, w, h, 0, 0, 0, None)
    try:
        if not host or gui.IsWindowVisible(host):
            raise RuntimeError('Expected a hidden host')
        command = [str(player / 'Rainshadow.exe'), '--wid', str(host), '--position', f'{x},{y}',
                   '--log-file', str(dest / 'engine.log'), '--resolution', f'{w}x{h}',
                   '--rendering-driver', 'vulkan', '--accessibility-driver', 'dummy', '--audio-driver', 'Dummy']
        if source:
            command[0:1] = [str(ROOT / 'runtime' / 'Godot_v4.8-stable_win64.exe'), '--path', str(ROOT)]
        if hz:
            command += ['--fixed-fps', str(hz)]
        # Godot writes the whole replay with synchronous audio on the
        # dummy driver. The inspection frames provide visual anchors for
        # the edit, including their original display clock and camera.
        if '--record-mix' in switches:
            command += ['--write-movie', str(dest / 'mix.avi')]
        command += ['--', '--inspect-field', '--set=' + name, *switches.split()]
        deadline = time.monotonic() + (360 if '--fracture' in switches or '--costume' in switches or '--sampling' in switches or '--startle' in switches or '--winter' in switches or '--plumes' in switches or '--tyres' in switches or '--yards' in switches or '--skyline' in switches or '--streets' in switches or '--motion' in switches or '--meadow' in switches or '--bays' in switches or '--rollover' in switches or '--scenery-art' in switches else 150)
        if timeout is not None:
            deadline = time.monotonic() + timeout
        start = lowest = api.GlobalMemoryStatusEx()['AvailPageFile']
        peak = 0
        with (dest / 'console.out').open('wb') as log, subprocess.Popen(
                command, cwd=ROOT if source else player, env=env, stdout=log, stderr=subprocess.STDOUT,
                creationflags=subprocess.CREATE_NO_WINDOW) as child:
            try:
                while child.poll() is None:
                    if gui.IsWindowVisible(host):
                        raise RuntimeError('Inspection host is no longer hidden')
                    if time.monotonic() > deadline:
                        raise RuntimeError(f'Inspection deadline reached. See {dest / "run.txt"}')
                    # Measure only the hidden child and overall commit margin.
                    lowest = min(lowest, api.GlobalMemoryStatusEx()['AvailPageFile'])
                    if reserve_mb and lowest < reserve_mb * 1024 ** 2:
                        raise SystemExit(f'Stopped hidden replay at the requested {reserve_mb} MiB '
                                         f'commit reserve. See {dest / "memory.txt"}')
                    try:
                        peak = max(peak, process.GetProcessMemoryInfo(int(child._handle))['PeakPagefileUsage'])
                    except api.error:  # The player may have exited since poll().
                        pass
                    events.MsgWaitForMultipleObjects((int(child._handle),), False, 250, win.QS_ALLINPUT)
                    gui.PumpWaitingMessages()
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait(5)
                (dest / 'memory.txt').write_text(
                    f'Initial commit available {start} bytes\nLowest sampled commit available {lowest} bytes\n'
                    f'Peak child commit {peak} bytes\n', encoding='utf-8')
    finally:
        gui.DestroyWindow(host)
    read_trace(dest, child.returncode)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--source', action='store_true', help='Run imported source in the hidden host')
    cli.add_argument('--timeout', type=int, help='Wall time in seconds for this replay, including loading')
    cli.add_argument('--reserve-mb', type=int, default=0,
                     help='Stop this replay if Windows commit headroom drops below this many MiB')
    cli.add_argument('scene', choices=SCENES)
    cli.add_argument('--name', help='New captures subdirectory. Defaults to scene + timestamp; no overwrites.')
    args = cli.parse_args()
    label = args.name or args.scene + datetime.now().strftime('-%Y%m%d-%H%M%S')
    if not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9_-]*', label):
        cli.error('Invalid capture name.')
    if args.reserve_mb < 0:
        cli.error('Reserve must be nonnegative.')
    if args.timeout is not None and args.timeout <= 0:
        cli.error('Timeout must be positive')
    replay(args.scene, label, args.source, args.reserve_mb, args.timeout)
