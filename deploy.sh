#!/usr/bin/env bash

set -e -u -o pipefail

cd "$(dirname "$0")"

if [ ! -f ".env" ]; then
    echo "ERREUR : le fichier .env est absent."
    exit 1
fi

git rev-parse --is-inside-work-tree > /dev/null

if [ "$(git branch --show-current)" != "main" ]; then
    echo "ERREUR : le déploiement doit être lancé depuis main."
    exit 1
fi

if [ -n "$(git status --porcelain)" ]; then
    echo "ERREUR : des modifications locales sont présentes."
    exit 1
fi

git fetch origin main

git merge --ff-only FETCH_HEAD

sudo docker compose up -d --build

sudo docker compose up -d --force-recreate --no-deps nginx

api_ready=0

for i in {1..10}; do
    if curl --fail --silent --show-error --output /dev/null http://127.0.0.1:7700/auth; then
        echo "L'API répond correctement."
        api_ready=1
        break
    fi

    echo "Tentative $i/10 : l'API ne répond pas encore."
    sleep 3
done

if [ "$api_ready" -ne 1 ]; then
    echo "ERREUR : l'API ne répond pas après 10 tentatives."

    sudo docker compose logs --tail=50 api nginx db

    exit 1
fi

sudo docker image prune -f

echo "Déploiement terminé avec succès !"