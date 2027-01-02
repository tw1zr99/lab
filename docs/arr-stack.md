# Arr stack

| Browser                               | Kubernetes service             | Sign-in              |
| ------------------------------------- | ------------------------------ | -------------------- |
| [Sonarr](https://sonarr.efym.net)     | `sonarr.default.svc:8989`      | Authelia OIDC        |
| [Radarr](https://radarr.efym.net)     | `radarr.default.svc:7878`      | Authelia OIDC        |
| [Prowlarr](https://prowlarr.efym.net) | `prowlarr.default.svc:9696`    | Traefik and Authelia |
| [qui](https://dl.efym.net)            | `qbittorrent.default.svc:7476` | Authelia OIDC        |

The [manifests](../kubernetes/apps/) deploy qui and qBittorrent with Gluetun in one pod.
Sonarr and Radarr use [Authelia](../kubernetes/infrastructure/controllers/authelia.yaml) at `https://login.efym.net` and trust `10.244.0.0/16`.

## Connect the apps

- **qui:** Use `http://127.0.0.1:8080` and the qBittorrent API key. After a reset, replace the key, save, and click **Retry**.
- **Sonarr and Radarr:** Use `qbittorrent.default.svc:8080` over HTTP with the same key. Set categories to `sonarr` and `radarr`, respectively.
- **Prowlarr:** Under **Settings → Apps**, use the internal HTTP URLs, each app’s API key, and **Full Sync**. Set **Prowlarr Server** to `http://prowlarr.default.svc:9696`.
- **New qBittorrent key:** Run `kubectl -n default port-forward svc/qbittorrent 8080:8080`. Sign in at `http://127.0.0.1:8080` as `admin`. A fresh profile prints a temporary password in the `qbittorrent` container log. Generate the key in **Options → Web UI → API Key**.

## VPN and storage

```sh
kubectl -n default exec deploy/qbittorrent -c gluetun -- wget -qO- -T 8 https://am.i.mullvad.net/json
kubectl -n default exec deploy/qbittorrent -c gluetun -- ip -4 route get 1.1.1.1
```

Verify that `mullvad_exit_ip` is `true` and the route uses `wg0`.
qBittorrent, Sonarr, and Radarr share `/downloads` from TrueNAS and run as UID/GID `1000:1000`.
The export uses **Mapall** to `root:wheel`. No remote path mapping is necessary.
Sonarr imports to `/tv`. Radarr imports to `/movies`.

## Backup and recovery

[VolSync](backup-restore.md) protects the Arr app volumes and `qbittorrent-config`. It does not cover `qui-data` or NFS.
If `qui-data` is lost, add the instance again. If qBittorrent starts with a fresh profile, replace the API key in all three clients.
