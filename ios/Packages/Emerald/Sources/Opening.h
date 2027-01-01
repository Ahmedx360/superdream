#ifndef EMERALD_OPENING_H
#define EMERALD_OPENING_H
#include <stdbool.h>
#include <stdint.h>

// Display-thread only. Call after stepping the identified English Emerald core.
// False means render the cartridge immediately, including during other naming tasks.
typedef enum {
  OpeningNone,
  OpeningTitle,
  OpeningMenu,
  OpeningBirch,
  OpeningTrainer,
  OpeningName,
  OpeningConfirm,
  OpeningOptions,
  OpeningTransfer,
  OpeningRegistration,
  OpeningCredits,
  OpeningStudio,
  OpeningLogo,
  OpeningMovie, // passive, no synthetic inputs
  OpeningTransition
} OpeningMode;
typedef enum {
  ToBirch,
  ToKeyboard,
  FromKeyboard,
  ToMovingVan,
  FromClock,
  NameRaterTag
} OpeningTransitionKind;
typedef enum {
  FilmPool,
  FilmAscent,
  FilmTrail,
  FilmToken,
  FilmEarth,
  FilmSea,
  FilmCloud,
  FilmStorm,
  FilmReveal
} OpeningShot;
typedef struct {
    OpeningMode mode;
    int cursor;          // menu row, or row * 8 + column on the keyboard
    int page, columns;   // upper, lower, symbols (0..2); commands are 32..34
    int actor;           // 0 offstage, 1 Birch, 2 Brendan, 3 May
    int held;            // last keys sampled by the game
    bool ready, waiting, dialogue, ball, girl;
    float opacity, light, shift, lotad, flash, scroll, turn, shrink;
    bool saved;
    int hours, minutes, badges, owned; // -1 for owned before receiving the Pokédex
    uint8_t options[6]; // speed, scene, style, sound, button mode, window frame
    int limit;          // trainer 7, PC box 8, Pokémon 10, Walda 15
    int species, gender;
    char subject[24];  // species name, box being renamed, or phrase prompt
    char nickname[32]; // retained under the post-naming PC message
    int number, inches, tenthsLb;
    char category[16];
    float exitProgress; // actual portrait position on the way back to battle
    uint32_t bootFrame; // cartridge clock for foliage and reflected light
    float letterScale[9]; // GAME FREAK in reading order, zero until each OBJ arrives
    float tint, rippleScale[3]; // blue palette sweep and concentric rings
    float emblem, handoff;      // studio seal and last ripple
    int dropX, dropY; // centre of the falling dew in cartridge coordinates
    OpeningShot shot;
    float camera; // normalized shot motion from BG scroll, affine zoom or task
                  // counters
    int riderX, runnerX;
    float rain[2][3]; // signed height of falling drops (negative), then
                      // positive ring scales
    OpeningTransitionKind transition;
    char gift[16]; // optional ROM label on the four-row title menu
} OpeningState;

// text = visible dialogue, registration entry, editable name, or Continue trainer name.
// keys = UTF-8, four rows
// of eight scalars (including spaces), empty outside naming.
bool openingRead(OpeningState *out, char text[256], char keys[128]);
// Passive handoffs only. Shared field loaders require uninterrupted provenance.
bool openingTransition(OpeningState *out, const OpeningState *previous);
// Requires a previously observed Continue selection in the same session.
bool openingContinueLoad(void);
bool openingFrame(uint32_t pixels[576]); // Live 3x3 window tiles at 8x8 per tile.
bool openingIcon(int species, uint32_t pixels[1024]); // Live 32x32 naming portrait
bool openingFront(int species, uint32_t pixels[4096]); // Live 64x64 registration portrait
#endif
