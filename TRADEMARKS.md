# Names and app icons

The superdream name, official logo, official app icon and distinctive wordmark are reserved to their respective owners. No trademark license is granted by the code or artwork licenses. The original brand assets include the official icon renderer under `branding/superdream`, its generated icon and the project wordmark in the repository header.

You may build and use an unmodified official checkout with its supplied branding for personal use. For independent distributions, use your own product name, icon and bundle identifier. Describe compatibility and credit the project accurately. Avoid suggesting endorsement, affiliation or official support. This policy leaves lawful descriptive use and other rights under applicable law intact.

## Build with your own name

After running the setup for your target, generate a project with the neutral icon and title using `python3 -B ios/Console/build.py --independent`. To supply your own 1024 × 1024 PNG, run

```sh
python3 -B ios/Console/build.py --independent \
  --name "Orchard" --bundle-id org.example.orchard --icon ./Orchard.png
```

Independent source kits omit the official icon and its generator. Their initial name is **Console**. A changed bundle identifier creates a separate app sandbox. Export backups from the original app before switching to another build. Retain upstream license notices even when you change branding.

Names used to identify compatible games and systems belong to their respective owners. The project does not claim sponsorship by those owners.
