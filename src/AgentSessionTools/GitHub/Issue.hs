{- | An issue as GitHub shows it: its number ('IssueNumber', with its
parser for a number read from a body's text) and its body ('Issue'),
whose task list a close-out's ticks rewrite.
-}
module AgentSessionTools.GitHub.Issue
    ( IssueNumber (..)
    , parseIssueNumber
    , issueNumberText
    , Issue (..)
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)

import Data.Text qualified as T


-- | An issue's number in its repository: 1 or more. A decoder builds it
-- from GitHub's number as sent; a number read from a body's text goes
-- through 'parseIssueNumber'.
newtype IssueNumber = IssueNumber {unIssueNumber :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | An issue number from an integer: 1 or more; 'Nothing' for zero or a
-- negative number, which name no issue.
parseIssueNumber :: Int -> Maybe IssueNumber
parseIssueNumber number
    | number >= 1 = Just $ IssueNumber number
    | otherwise = Nothing


-- | The number as text, without a sign: @34@ from issue 34.
issueNumberText :: IssueNumber -> Text
issueNumberText number = T.pack $ show number.unIssueNumber


-- | One issue of the repository, as GitHub last showed it.
data Issue = Issue
    { number :: IssueNumber
    -- ^ Its number.
    , body :: Text
    -- ^ Its body, byte for byte as GitHub holds it (its line ends kept);
    -- empty when GitHub sent @null@.
    }
    deriving stock (Eq, Show)
