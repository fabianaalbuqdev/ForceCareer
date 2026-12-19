import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import ShellController from "controllers/shell_controller"

export const application = Application.start()
application.register("shell", ShellController)
