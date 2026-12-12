mock_provider "github" {
  mock_data "github_user" {
    defaults = {
      id    = "352451293"
      login = "mentroo-owner"
    }
  }
  mock_data "github_repository" {
    defaults = {
      name    = "mentroo"
      repo_id = 1445682848
    }
  }
}

variables {
  owner      = "mentroo-owner"
  repository = "mentroo"
}

run "immutable_subject" {
  command = plan
  assert {
    condition     = output.repository_subject == "mentroo-owner@352451293/mentroo@1445682848"
    error_message = "The subject must match the repository's immutable GitHub identity."
  }
}

run "different_repository" {
  command = plan
  variables {
    owner      = "another-owner"
    repository = "another-app"
  }
  override_data {
    target = data.github_user.owner[0]
    values = {
      id    = "123456"
      login = "another-owner"
    }
  }
  override_data {
    target = data.github_repository.app[0]
    values = {
      name    = "another-app"
      repo_id = 789012
    }
  }
  assert {
    condition     = output.repository_subject == "another-owner@123456/another-app@789012"
    error_message = "Changing repositories must use the newly discovered names and IDs."
  }
}

run "legacy_subject" {
  command = plan
  variables {
    use_immutable_subject = false
  }
  assert {
    condition     = output.repository_subject == "mentroo-owner/mentroo"
    error_message = "Legacy mode must use the name-only subject."
  }
}

run "missing_repository" {
  command = plan
  override_data {
    target = data.github_repository.app[0]
    values = {
      repo_id = 0
    }
  }
  expect_failures = [data.github_repository.app[0]]
}
