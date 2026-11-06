#!/bin/sh

# If a command fails then the deploy stops
set -e

printf "\033[0;32mDeploying updates to GitHub...\033[0m\n"

# Build the project.
# Remove the previous build (except the public/.git repo) so deleted or
# renamed posts don't stay live. CNAME and ads.txt now live in static/.
find public -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
hugo --minify

# Go To Public folder
cd public

# Add changes to git.
git add .

# Commit changes.
msg="rebuilding site $(date)"
if [ -n "$*" ]; then
	msg="$*"
fi
git commit -m "$msg"

# Push source and build repos.
git push origin master
