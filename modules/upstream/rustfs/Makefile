.PHONY: release
release:
	@if cog bump --auto --dry-run 2>/dev/null | grep -q "No conventional commits for your repository that required a bump"; then \
		echo "Only non-bumping commits (chore, ci, ...) since last tag; falling back to patch bump"; \
		cog bump --patch; \
	else \
		cog bump --auto; \
	fi
