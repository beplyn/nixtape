# Could be added

Apps that came up and might be worth it later, with what they'd take on hoststop. Nothing here
runs; adding one is a manifest, an `apps.nix` entry and hoststop's app list ([layout.md](layout.md)).

| App           | What for                                                        | It would need                                     |
|---------------|-----------------------------------------------------------------|---------------------------------------------------|
| Pinchflat     | Subscribe to YouTube channels, new videos land in Jellyfin itself | One container, a `/video/youtube` library; MeTube stays for one-off links |
| Ente (museum) | Ente Auth's sync server: 2FA codes with icons, end-to-end encrypted | museum and Postgres, maybe S3 (MinIO or Garage), a fixed sign-up code instead of mail; no Pocket ID |
| AdventureLog  | Trips, places and a visited-countries map, next to AirTrail      | Backend, frontend and PostGIS; Pocket ID           |
